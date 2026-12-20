-- Existing homes retain their historical date boundary.
alter table households add column timezone text not null default 'Europe/Amsterdam';
create function validate_home_zone() returns trigger language plpgsql set search_path = public as $$
begin
  if not exists (select from pg_timezone_names where name = new.timezone) then
    raise exception 'Unknown time zone';
  end if;
  return new;
end $$;
create trigger home_zone before insert or update of timezone on households
for each row execute function validate_home_zone();

create index members_by_home on members(household_id, created_at);
create index tasks_by_home on tasks(household_id, created_at, id);
create index completed_week on plan_items(household_id, done_at) where status = 'done';
create index completion_by_task on plan_items(task_id, done_at desc) where status = 'done';
create index reminders_by_person on plan_items(user_id, date) where status = 'todo';
create index subscriptions_by_person on push_subscriptions(user_id);
create index pending_by_person on outbox(user_id, tag) where sent_at is null;

drop policy own on members;
create policy roster on members for select to authenticated using (household_id = my_household());
create policy self_update on members for update to authenticated
using (user_id = auth.uid()) with check (user_id = auth.uid() and household_id = my_household());
drop policy own on households;
create policy household_read on households for select to authenticated using (id = my_household());
create policy household_update on households for update to authenticated using (id = my_household()) with check (id = my_household());
-- Check references without exposing private profile fields to housemates.
create function is_housemate(person uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select from members m where m.user_id = person and m.household_id = my_household())
$$;
revoke all on function is_housemate(uuid) from public, anon;
grant execute on function is_housemate(uuid) to authenticated;

drop policy own on outbox;
create policy send_household on outbox for insert to authenticated with check (
  household_id = my_household() and is_housemate(outbox.user_id)
  and length(title) <= 256 and length(body) <= 2048 and sent_at is null
);
create policy read_own on outbox for select to authenticated using (user_id = auth.uid());
create policy cancel_own on outbox for delete to authenticated using (user_id = auth.uid());
create policy local_items on plan_items as restrictive for all to authenticated
using (household_id = my_household()) with check (
  exists (select from tasks t where t.id = plan_items.task_id and t.household_id = plan_items.household_id)
  and not exists (select from unnest(array[user_id, done_by, helper, swap_to]) as ids(person)
    where person is not null and not is_housemate(person))
  and minutes between 1 and 480
);
create policy local_tasks on tasks as restrictive for all to authenticated
using (household_id = my_household()) with check (
  (assignee is null or is_housemate(tasks.assignee))
  and (created_by is null or is_housemate(tasks.created_by))
);
revoke execute on function create_household(text), join_household(text,text) from public, anon;
grant execute on function create_household(text), join_household(text,text) to authenticated;
create or replace function create_household(my_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare hid uuid;
begin
  insert into households default values returning id into hid;
  insert into members(user_id,household_id,name) values(auth.uid(),hid,trim(my_name));
  return hid;
end $$;
create or replace function join_household(code text, my_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare hid uuid;
begin
  select id into hid from households where invite_code = upper(trim(code)) for update;
  if hid is null or (select count(*) from members where household_id = hid) >= 8 then
    raise exception 'Invalid invitation or household full';
  end if;
  insert into members(user_id,household_id,name) values(auth.uid(),hid,trim(my_name));
  return hid;
end $$;

-- Pending messages are only claimed in bounded batches.
create or replace function claim_outbox() returns setof outbox
language sql security definer set search_path = public as $$
  update outbox set sent_at = now()
  where id in (select id from outbox where sent_at is null and send_at <= now()
    order by send_at, id limit 100 for update skip locked)
  returning *
$$;
create function claim_reminders() returns table(user_id uuid, household_id uuid, name text, lang text, timezone text, today date)
language sql security definer set search_path = public as $$
  with due as (
    select m.user_id, h.timezone, (now() at time zone h.timezone)::date as today
    from members m join households h on h.id = m.household_id
    where m.fallback_time <= (now() at time zone h.timezone)::time
      and m.reminded_on is distinct from (now() at time zone h.timezone)::date
      and not m.snooze_on_arrive and (m.snooze_until is null or m.snooze_until <= now())
      and coalesce(m.notify->>'reminder','true') <> 'false'
      and exists(select from push_subscriptions s where s.user_id = m.user_id)
    order by m.fallback_time, m.user_id limit 100 for update of m skip locked
  )
  update members m set reminded_on = due.today from due where m.user_id = due.user_id
  returning m.user_id, m.household_id, m.name, m.lang, due.timezone, due.today
$$;
revoke all on function claim_reminders() from public, anon, authenticated;
grant execute on function claim_reminders(), claim_outbox() to service_role;
alter table tasks add column if not exists time_of_day text check (time_of_day in ('morning', 'afternoon', 'evening'));

create or replace function finish_home_setup(profile jsonb, starter jsonb) returns uuid
language plpgsql security invoker set search_path = public as $$
declare hid uuid;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  select household_id into hid from members where user_id = auth.uid();
  if hid is not null then return hid; end if;
  if profile->>'path' = 'join' then
    hid := join_household(profile->>'code', profile->>'name');
  else
    hid := create_household(profile->>'name');
    update households set timezone = coalesce(profile->>'timezone','Europe/Amsterdam'), size = (profile->>'size')::integer,
      rooms = array(select jsonb_array_elements_text(profile->'rooms')),
      rest_days = array(select jsonb_array_elements_text(profile->'rest'))::int[],
      block_minutes = (profile->>'block')::integer, home_layout = profile->'layout'
    where id = hid;
    insert into tasks (household_id,catalog_id,title,room,minutes,effort,recurrence,weekdays,interval_days,time_of_day)
      select hid,s.catalog_id,s.title,s.room,s.minutes,s.effort,s.recurrence,s.weekdays,s.interval_days,s.time_of_day
      from jsonb_to_recordset(starter) as s(catalog_id text,title text,room text,minutes int,effort int,recurrence text,weekdays int[],interval_days int,time_of_day text);
  end if;
  update members set color = profile->>'color', lang = profile->>'lang',
    fallback_time = (profile->>'reminder')::time where user_id = auth.uid();
  return hid;
end $$;

create or replace function log_done(task uuid, at timestamptz default now(), with_user uuid default null, minutes int default null)
returns void language plpgsql security invoker set search_path = public as $$
declare
  t tasks;
  d date := (at at time zone (select timezone from households where id = my_household()))::date;
  mins int;
begin
  select * into t from tasks where id = task;
  if t.id is null then raise exception 'Taak niet gevonden'; end if;
  mins := greatest(1, least(coalesce(minutes, t.minutes), 480));
  insert into plan_items (household_id, date, task_id, user_id, minutes, status, done_at, done_by, helper, extra)
  values (t.household_id, d, t.id, auth.uid(), mins, 'done', at, auth.uid(), with_user, true)
  on conflict (date, task_id) do update
    set status = 'done', done_at = excluded.done_at, done_by = excluded.done_by, minutes = excluded.minutes,
        helper = coalesce(excluded.helper, plan_items.helper), swap_to = null;
  update tasks set last_done_at = greatest(coalesce(last_done_at, at), at), postponed_to = null,
    archived = case when recurrence = 'once' then true else archived end
  where id = t.id;
end $$;

-- Only the signed-in member can read their own arrival URL.
drop policy roster on members;
create policy read_self on members for select to authenticated using (user_id = auth.uid());
create function household_roster() returns table(
  user_id uuid, household_id uuid, name text, color text, timer_ends_at timestamptz,
  snooze_reason text, lang text
) language sql stable security definer set search_path = public as $$
  select m.user_id,m.household_id,m.name,m.color,m.timer_ends_at,m.snooze_reason,m.lang
  from members m where m.household_id = my_household() order by m.created_at
$$;
revoke all on function household_roster() from public, anon;
grant execute on function household_roster() to authenticated;

-- The cron job reads the credential at execution time. Clients have no access.
create schema if not exists tidy_private;
revoke all on schema tidy_private from public, anon, authenticated;
create table tidy_private.worker (singleton boolean primary key check (singleton), token uuid not null default gen_random_uuid());
insert into tidy_private.worker(singleton) values(true);
create function is_tidy_worker(candidate text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select from tidy_private.worker where token::text = candidate)
$$;
revoke all on function is_tidy_worker(text) from public, anon, authenticated;
grant execute on function is_tidy_worker(text) to service_role;
