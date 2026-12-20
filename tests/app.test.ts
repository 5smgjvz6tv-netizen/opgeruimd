import { test } from 'node:test'
import assert from 'node:assert/strict'
import { nl, en } from '../src/lib/i18n'
import { CATALOG } from '../src/lib/catalog'
import { CATALOG_EN, GROUPS_EN } from '../src/lib/catalog.en'
import { guess } from '../src/lib/rooms'
import { initialLayout, resizeLayout, starterTasks, toggleRoom } from '../src/lib/homeLayout'
import { localDate, addDays, planDay, points, dueSince, type Task } from '../supabase/functions/_shared/planner'

test('all translations and placeholders', () => {
  const tokens = (s:string) => [...new Set(s.match(/{\w+}/g) ?? [])].sort()
  assert.deepEqual(Object.keys(en).sort(), Object.keys(nl).sort())
  for (const [k,v] of Object.entries(nl)) {
    const translated = en[k as keyof typeof en]
    assert.ok(translated.trim(), k)
    assert.deepEqual(tokens(translated), tokens(v), k)
  }
})
test('every room and chore has an English title', () => {
  for (const group of CATALOG) {
    assert.ok(GROUPS_EN[group.id], group.id)
    for (const t of group.tasks) assert.ok(CATALOG_EN[t.id]?.title, t.id)
  }
})
for (let n=1;n<=4;n++) test(n+' floors', () => {
  const home = resizeLayout(initialLayout(), n)
  assert.ok(home.floors[0].includes('keuken'))
  assert.ok(home.floors[Math.min(n-1,1)].includes('slaapkamer'))
  if (n>1) assert.ok(home.floors[n-1].includes('was'))
  if (n>=3) assert.ok(home.floors[n-1].includes('zolder'))
  assert.ok(!resizeLayout(toggleRoom(home,0,'keuken'), 2).floors.flat().includes('keuken'))
})
test('cat and cleaner', () => {
  const tasks = starterTasks({...initialLayout(),cat:true,hasCleaner:true})
  assert.ok(tasks.some(t => t.id === 'p-bak'))
  assert.ok(!tasks.some(t => t.id.startsWith('v-zuig')))
})
test('English task hints', () => {
  assert.equal(guess('Load the dishwasher').room,'keuken')
  assert.equal(guess('Vacuum').minutes,15)
})
test('calendar across zones and leap days', () => {
  const t = '2026-03-08T03:00:00Z'
  assert.equal(localDate(t,'America/New_York'),'2026-03-07')
  assert.equal(localDate(t,'Asia/Tokyo'),'2026-03-08')
  assert.equal(addDays('2028-02-28',1),'2028-02-29')
})
const task = { id:'1',minutes:5,created_at:'2026-01-01T10:00:00Z',recurrence:'once',effort:2 } as Task
const round = {tasks:[task],members:[{user_id:'a'},{user_id:'b'}],date:'2026-12-20',blockMinutes:15,restDays:[],weekLoad:{a:90},existing:[]}
test('rest day', () => assert.equal(planDay({...round,restDays:[6]}).length,0))
test('share fairly', () => assert.equal(planDay(round)[0].user_id,'b'))
test('assigned task', () => assert.equal(planDay({...round,tasks:[{...task,assignee:'a'}]})[0].user_id,'a'))
test('no duplicates', () => assert.equal(planDay({...round,existing:planDay(round)}).length,0))
test('XP and postponement', () => {
  assert.equal(points(5,3),8)
  assert.equal(dueSince({...task,postponed_to:'2026-12-22'},round.date),null)
})
test('tasks use the home calendar even when the worker is in a different time zone', () => {
  const item = {...task, created_at:'2026-03-08T03:00:00Z'}
  assert.equal(dueSince(item,'2026-03-07','America/New_York'),'2026-03-07')
  assert.equal(dueSince(item,'2026-03-07','Asia/Tokyo'), null)
})
test('a failed plan can be retried', async () => {
  const {ensurePlan} = await import('../supabase/functions/_shared/planner')
  let deleted = false
  const mock = {
    from(table: string) {
      return {
        upsert: () => ({select: () => ({data:[{}]})}),
        select: () => ({eq: () => ({single: () => ({error: new Error('test failure')})})}),
        delete: () => ({eq: () => ({eq: () => {deleted = table === 'plan_days'}})}),
      }
    },
  }
  await assert.rejects(ensurePlan(mock, 'household',round.date), /test failure/)
  assert.equal(deleted,true)
})
