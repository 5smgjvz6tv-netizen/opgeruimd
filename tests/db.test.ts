import test from 'node:test'
import assert from 'node:assert/strict'
import { PGlite } from '@electric-sql/pglite'
import { readdirSync, readFileSync } from 'node:fs'

test('Postgres migrations, access rules, offline sync, deletion and 1,250 reminders', async () => {
  const db = new PGlite()
  try {
    await db.exec(`create role anon; create role authenticated; create role service_role;
      create schema auth; create table auth.users(id uuid primary key default gen_random_uuid());
      create function auth.uid() returns uuid language sql stable as $$ select current_setting('app.uid',true)::uuid $$;
      grant usage on schema auth to authenticated;
      create publication supabase_realtime;`)
    for (const file of readdirSync('supabase/migrations').sort()) {
      try { await db.exec(readFileSync('supabase/migrations/' + file, 'utf8')) }
      catch (e) { throw new Error(file + ': ' + e.message) }
    }
    const rows = async (q: string) => (await db.query(q)).rows as any[]
    const value = async (q: string) => Object.values((await rows(q))[0])[0]
    await db.exec('grant select,insert,update,delete on all tables in schema public to authenticated')
    const users = await rows('insert into auth.users select gen_random_uuid() from generate_series(1,3) returning id')
    const login = (i: number) => db.exec("set role authenticated; set app.uid = '" + users[i].id + "'")
    await login(0)
    const home = await value(`select finish_home_setup('{"name":"Sam","size":2,"block":15,"lang":"en","color":"green","timezone":"America/New_York","rooms":[],"rest":[]}', '[]')`)
    assert.equal(await value('select timezone from households'), 'America/New_York')
    const code = await value('select invite_code from households')
    const task = await value(`insert into tasks(household_id,title) values('${home}','Test') returning id`)
    await db.exec(`select log_done('${task}','2026-03-08T03:00:00Z')`)
    assert.equal(await value('select date::text from plan_items'), '2026-03-07')
    await db.exec('select sync_round_check(id,false,done_at,now()) from plan_items')
    assert.equal(await value('select status from plan_items'), 'todo')
    await login(1)
    await db.exec(`select join_household('${code}','Bo')`)
    assert.equal((await rows('select * from household_roster()')).length, 2)
    assert.equal((await rows('select arrive_token from members')).length, 1)
    await db.exec(`update tasks set assignee='${users[0].id}'`)
    await db.exec(`insert into outbox(household_id,user_id,title,body) values(my_household(),'${users[0].id}','x','y')`)
    assert.equal((await rows("update members set name='Bo' returning user_id")).length, 1)
    assert.equal((await rows('delete from households returning id')).length, 0)
    await login(2)
    await db.exec("select create_household('Lee')")
    assert.equal(await value('select count(*)::int from tasks'), 0)
    await assert.rejects(db.exec(`insert into outbox(household_id,user_id,title,body) values(my_household(),'${users[0].id}','x','y')`))
    await assert.rejects(db.exec('select claim_reminders()'))
    await assert.rejects(db.exec('select token from tidy_private.worker'))
    await assert.rejects(db.exec("select is_tidy_worker('test')"))
    await db.exec('select delete_my_account(); reset role')
    assert.equal(await value('select count(*)::int from households'), 1)
    await db.exec(`insert into auth.users select gen_random_uuid() from generate_series(1,1250);
      insert into households(id,invite_code,timezone)
        select id, id::text, case when row_number() over () % 2 = 0 then 'Asia/Tokyo' else 'America/New_York' end
        from auth.users where id not in (select user_id from members);
      insert into members(user_id,household_id,name,fallback_time) select id,id,'Fixture','00:00' from households where id <> '${home}';
      insert into push_subscriptions(endpoint,user_id,p256dh,auth) select user_id::text,user_id,'x','y' from members where name='Fixture';`)
    const seen = new Set()
    for (let i=0;i<14;i++) {
      const group = await rows('select * from claim_reminders()')
      assert.ok(group.length <= 100)
      for (const r of group) { assert.ok(!seen.has(r.user_id)); seen.add(r.user_id) }
    }
    assert.equal(seen.size, 1250)
    await db.exec(`insert into outbox(household_id,user_id,title,body) select household_id,user_id,'fixture','text' from members where name='Fixture'`)
    assert.equal((await rows('select * from claim_outbox()')).length, 100)
    assert.equal(await value('select count(*)::int from outbox where sent_at is null'),1151)
  } finally { await db.close() }
})
