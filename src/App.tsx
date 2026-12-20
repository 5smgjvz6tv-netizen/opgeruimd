import { scheduleLocal } from './lib/native'
import { useEffect, useMemo, useState, useRef, useSyncExternalStore } from 'react'
import type { Session } from '@supabase/supabase-js'
import { Icon } from './components/Icon'
import { LogSheet } from './components/LogSheet'
import { TaskSheet } from './components/TaskSheet'
import { actions, Ctx, sb, useHousehold, type Task } from './lib/data'
import { lang, langChoice, t } from './lib/i18n'
import { loadDraft } from './lib/setup'
import { Onboard } from './screens/Onboard'
import { Settings } from './screens/Settings'
import { Tasks } from './screens/Tasks'
import { Today } from './screens/Today'
import { Together } from './screens/Together'
import { OfflineRound } from './screens/OfflineRound'
import { Tour } from './screens/Tour'
import { applyDraft } from './lib/setup'

function subscribeLanguage(update: () => void) {
  window.addEventListener('opgeruimd-language', update)
  return () => window.removeEventListener('opgeruimd-language', update)
}
export function App() {
  useSyncExternalStore(subscribeLanguage, () => lang + langChoice())
  const [recovery, setRecovery] = useState(false)
  const [session, setSession] = useState<Session | null | undefined>(undefined)
  useEffect(() => {
    let uid = localStorage.getItem('opgeruimd.last-user')
    const { data } = sb.auth.onAuthStateChange((event, s) => {
      if (s) { uid = s.user.id; localStorage.setItem('opgeruimd.last-user', uid) }
      else if (event === 'SIGNED_OUT') {
        if (uid) localStorage.removeItem('opgeruimd.round.' + uid)
        localStorage.removeItem('opgeruimd.last-user')
        scheduleLocal()
      }
      if (event === 'PASSWORD_RECOVERY') setRecovery(true)
      if (!s) setRecovery(false)
      setSession(s)
    })
    return () => data.subscription.unsubscribe()
  }, [])
  const lastUser = !session && !navigator.onLine && localStorage.getItem('opgeruimd.last-user')
  if (lastUser) return <OfflineRound uid={lastUser} retry={() => location.reload()} message="" />
  if (session === undefined) return <Splash />
  if (!session) return <Onboard onDone={() => {}} />
  if (recovery) return <NewPassword done={() => setRecovery(false)} />
  return <Home userId={session.user.id} key={session.user.id} />
}

type Tab = 'today' | 'tasks' | 'together' | 'settings'

function Home({ userId }: { userId: string }) {
  const { data, setData, load, unavailable, syncError } = useHousehold(userId)
  const alertKey = JSON.stringify([data?.me.user_id, data?.me.notify, data?.me.fallback_time, data?.me.timer_ends_at, data?.me.snooze_until, data?.household.rest_days, lang, new Date().toDateString()])
  useEffect(() => {
    if (!data) return
    const update = () => scheduleLocal(data)
    update()
    window.addEventListener('alerts-enabled', update)
    return () => window.removeEventListener('alerts-enabled', update)
  }, [alertKey])
  const [tab, setTab] = useState<Tab>('today')
  const [sheet, setSheet] = useState<{ open: boolean; task: Task | null }>({ open: false, task: null })
  const [log, setLog] = useState<{ open: boolean; task: Task | null }>({ open: false, task: null })
  const [applying, setApplying] = useState(false)
  const [setupAttempt, setSetupAttempt] = useState(0)
  const [setupError, setSetupError] = useState('')
  const attempted = useRef(false)
  useEffect(() => {
    if (data === undefined || unavailable || attempted.current) return
    if (data) { sessionStorage.removeItem('opgeruimd.signup-email'); return }
    const draft = loadDraft()
    const signup = sessionStorage.getItem('opgeruimd.signup-email')
    if (!signup || !draft?.name) return
    attempted.current = true
    setApplying(true)
    sb.auth.getSession().then(async ({ data: auth }) => {
      if (auth.session?.user.email?.toLowerCase() === signup) {
        await applyDraft(draft); await load()
      }
      sessionStorage.removeItem('opgeruimd.signup-email')
    }).catch(e => setSetupError(e.message)).finally(() => setApplying(false))
  }, [data, unavailable, userId, load, setupAttempt])
  const value = useMemo(() => data && { d: data, act: actions(data, (fn) => setData((x) => (x ? fn(x) : x)), load) }, [data, setData, load])
  const go = (x: Tab) => { setTab(x); scrollTo({ top: 0 }) }

  if (unavailable) return <OfflineRound uid={userId} retry={load} message={syncError} />
  if (setupError) return <main className="ob"><p role="alert">{setupError}</p><button className="btn primary" onClick={() => { attempted.current = false; setSetupError(''); setSetupAttempt(n => n + 1) }}>{t('offline.retry')}</button></main>
  if (data === undefined || applying) return <Splash />
  if (data === null || !value) return <Onboard authed userId={userId} onDone={load} />
  if (!data.me.onboarded_at) {
    return (
      <Ctx.Provider value={value}>
        <Tour onDone={(start) => { value.act.patchMe({ onboarded_at: new Date().toISOString() }); go('today'); if (start) value.act.startTimer(data.household.block_minutes) }} />
      </Ctx.Provider>
    )
  }
  const TABS: { id: Tab; label: string; icon: string }[] = [
    { id: 'today', label: t('tab.today'), icon: 'today' },
    { id: 'tasks', label: t('tab.tasks'), icon: 'list' },
    { id: 'together', label: data.solo ? t('tab.progress') : t('tab.together'), icon: data.solo ? 'chart' : 'people' },
    { id: 'settings', label: t('tab.settings'), icon: 'gear' },
  ]
  const openLog = (task: Task | null = null) => setLog({ open: true, task })

  return (
    <Ctx.Provider value={value}>
      <main className="app">
        {tab === 'today' && <Today goSettings={() => go('settings')} goProgress={() => go('together')} onLog={() => openLog()} onAdd={() => setSheet({ open: true, task: null })} />}
        {tab === 'tasks' && <Tasks onAdd={() => setSheet({ open: true, task: null })} onEdit={(task) => setSheet({ open: true, task })} />}
        {tab === 'together' && <Together />}
        {tab === 'settings' && <Settings />}
      </main>
      <nav className="tabbar">
        <span className="tab-ind" style={{ transform: `translateX(${TABS.findIndex((x) => x.id === tab) * 100}%)` }} />
        {TABS.map((x) => (
          <button key={x.id} className={tab === x.id ? 'on' : ''} onClick={() => go(x.id)} aria-current={tab === x.id ? 'page' : undefined}>
            <Icon name={x.icon} size={22} /><span>{x.label}</span>
          </button>
        ))}
      </nav>
      <TaskSheet open={sheet.open} task={sheet.task} onClose={() => setSheet((s) => ({ ...s, open: false }))}
        onLogDone={(task) => { setSheet((s) => ({ ...s, open: false })); setTimeout(() => openLog(task), 300) }} />
      <LogSheet open={log.open} preset={log.task} onClose={() => setLog((s) => ({ ...s, open: false }))} />
    </Ctx.Provider>
  )
}

const Splash = () => <div className="splash"><img src={import.meta.env.BASE_URL + 'bas-rubber.webp'} alt="" className="app-icon" /></div>

function NewPassword({ done }: { done: () => void }) {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(false)
  return <main className="ob"><form className="ob-body" onSubmit={async event => {
    event.preventDefault()
    const password = String(new FormData(event.currentTarget).get('password'))
    setBusy(true)
    const result = await sb.auth.updateUser({ password })
    setBusy(false)
    if (result.error) setError(true)
    else done()
  }}>
    <h1 className="ob-title">{t('reset')}</h1>
    <input className="field" name="password" type="password" autoComplete="new-password" minLength={6} required placeholder={t('ob.password')} aria-label={t('ob.password')} />
    {error && <p role="alert">{t('common.failed')}</p>}
    <button className="btn primary block" disabled={busy}>{t('reset')}</button>
    <button type="button" className="btn ghost" onClick={() => sb.auth.signOut({ scope: 'local' })}>{t('common.cancel')}</button>
  </form></main>
}
