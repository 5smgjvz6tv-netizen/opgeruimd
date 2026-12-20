import { Capacitor } from '@capacitor/core'
import { LocalNotifications as alerts } from '@capacitor/local-notifications'
import { Directory, Filesystem } from '@capacitor/filesystem'
import { Share } from '@capacitor/share'
import type { Data } from './data'
import { t } from './i18n'

export const native = Capacitor.isNativePlatform()
export const webHome = 'https://opgeruimd.vercel.app/'
export async function shareFile(path: string, file: Blob) {
  const data = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader()
    reader.onerror = reject
    reader.onload = () => resolve(String(reader.result).split(',')[1])
    reader.readAsDataURL(file)
  })
  const options = { path, directory: Directory.Cache }
  const { uri } = await Filesystem.writeFile({ ...options, data })
  try { await Share.share({ title: 'TidyRally', files: [uri] }) }
  finally { await Filesystem.deleteFile(options) }
}

export function invite(code: string) {
  const info = { title: 'TidyRally', text: t('prog.inviteSub') + ' ' + code, url: webHome }
  return (native ? Share.share(info) : navigator.share ? navigator.share(info) : navigator.clipboard.writeText(code)).catch(() => {})
}

export async function testAlert() {
  await alerts.schedule({ notifications: [{ id: 20, title: t('push.testT'), body: t('push.testB') }] })
}

// Serialize updates so a logout cannot leave a previous player's reminders behind.
let queued = Promise.resolve()
export function scheduleLocal(data?: Data) {
  if (!native) return
  queued = queued.then(async () => {
    const { notifications } = await alerts.getPending()
    if (notifications.length) await alerts.cancel({ notifications })
    if (!data || (await alerts.checkPermissions()).display !== 'granted') return
    const { me, household } = data
    const snooze = Date.parse(me.snooze_until ?? '')
    const isTomorrow = new Date(snooze).toTimeString().startsWith('00:00:00')
    const timer = Date.parse(me.timer_ends_at ?? '')
    const now = Date.now()
    const requests = []
    if (timer > now && me.notify.timer !== false) requests.push({ id: 1, title: t('push.timerT'), body: t('push.timerB'), schedule: { at: new Date(timer) } })
    if (me.notify.reminder !== false) {
      const reminder = { title: 'TidyRally', body: t('push.snoozeT') }
      if (snooze > now && !isTomorrow) requests.push({ ...reminder, id: 2, schedule: { at: new Date(snooze) } })
      if (me.fallback_time) {
        const [hour, minute] = me.fallback_time.split(':').map(Number)
        for (let i = 0; i < 28; i++) {
          const at = new Date(now)
          at.setDate(at.getDate() + i)
          at.setHours(hour, minute, 0, 0)
          if (+at <= now || +at <= snooze || household.rest_days.includes((at.getDay() + 6) % 7)) continue
          requests.push({ ...reminder, id: 100 + i, schedule: { at } })
        }
      }
    }
    if (requests.length) await alerts.schedule({ notifications: requests })
  }).catch(() => console.warn('Local notifications unavailable'))
}
