import { db, json, push, reminder } from '../_shared/push.ts'
import { ensurePlan, localDate } from '../_shared/planner.ts'

async function batch<T>(rows: T[], work: (row: T) => Promise<void>) {
  let failed = 0
  for (let i = 0; i < rows.length; i += 8) {
    const results = await Promise.allSettled(rows.slice(i, i + 8).map(work))
    failed += results.filter(result => result.status === 'rejected').length
  }
  return failed
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return json({})
  if (req.method !== 'POST') return json({}, 405)
  const worker = req.headers.get('x-tidy-worker')
  if (worker) {
    const { data: ok } = await db.rpc('is_tidy_worker', { candidate: worker })
    if (!ok) return json({}, 403)
  } else {
    const jwt = req.headers.get('authorization')?.match(/^Bearer (.+)$/i)?.[1]
    if (!jwt || (await db.auth.getUser(jwt)).error) return json({}, 401)
  }
  const { data: due, error } = await db.rpc('claim_outbox')
  if (error) return json({ ok: false }, 503)
  const failed = await batch(due ?? [], async (o: Record<string, string>) => {
    if (o.tag !== 'snooze') return push(o.user_id, { title: o.title, body: o.body, tag: o.tag })
    const { data: m } = await db.from('members').select('*, households(timezone)').eq('user_id', o.user_id).single()
    if (!m || (!m.snooze_until && !m.snooze_on_arrive)) return
    const msg = await reminder(m, localDate(new Date(), m.households.timezone), 'snooze')
    await db.from('members').update({ snooze_until: null, snooze_reason: null, snooze_on_arrive: false }).eq('user_id', o.user_id)
    if (msg) await push(o.user_id, msg)
  })
  // Immediate client flushes should never scan all households.
  if (!worker) return json({ ok: !failed, failed })
  const { data, error: claimError } = await db.rpc('claim_reminders')
  if (claimError) return json({ ok: false }, 503)
  const errors = await batch(data ?? [], async (m: { user_id: string; household_id: string; today: string; timezone: string; name: string; lang: string }) => {
    try {
      await ensurePlan(db, m.household_id, m.today, m.timezone)
      const msg = await reminder(m, m.today, 'time')
      if (msg) await push(m.user_id, msg)
    } catch (error) {
      await db.from('members').update({ reminded_on: null }).eq('user_id', m.user_id).eq('reminded_on', m.today)
      throw error
    }
  })
  return json({ ok: !failed && !errors, failed: failed + errors }, failed || errors ? 503 : 200)
})
