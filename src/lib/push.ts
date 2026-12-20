import { native } from './native'
import { LocalNotifications } from '@capacitor/local-notifications'
import { t } from './i18n'
import { VAPID_PUBLIC_KEY } from '../config'
import { sb } from './data'

export const isIOS = /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
export const isStandalone = native || matchMedia('(display-mode: standalone)').matches || (navigator as { standalone?: boolean }).standalone === true
export const pushSupported = native || 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window

export function registerSW() {
  if (!native && 'serviceWorker' in navigator) navigator.serviceWorker.register(import.meta.env.BASE_URL + 'sw.js').catch(console.error)
}

const b64 = (s: string) => {
  const p = '='.repeat((4 - (s.length % 4)) % 4)
  return Uint8Array.from(atob((s + p).replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0))
}

export async function pushState(): Promise<'on' | 'off' | 'denied' | 'unsupported'> {
  if (native) {
    const { display } = await LocalNotifications.checkPermissions()
    return display === 'granted' ? 'on' : display === 'denied' ? 'denied' : 'off'
  }
  if (!pushSupported) return 'unsupported'
  if (Notification.permission === 'denied') return 'denied'
  if (Notification.permission !== 'granted') return 'off'
  const reg = await navigator.serviceWorker.getRegistration()
  const sub = await reg?.pushManager.getSubscription()
  return sub ? 'on' : 'off'
}

/** Moet vanuit een tik worden aangeroepen (iOS-eis). */
export async function enablePush(userId: string) {
  if (native) {
    if ((await LocalNotifications.requestPermissions()).display !== 'granted') throw new Error(t('set.notifDenied'))
    window.dispatchEvent(new Event('alerts-enabled'))
    return
  }
  if ((await Notification.requestPermission()) !== 'granted') throw new Error(t('set.notifDenied'))
  const reg = await navigator.serviceWorker.ready
  const sub = (await reg.pushManager.getSubscription()) ??
    (await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: b64(VAPID_PUBLIC_KEY) }))
  const j = sub.toJSON()
  const { error } = await sb.from('push_subscriptions').upsert({
    endpoint: sub.endpoint, user_id: userId, p256dh: j.keys!.p256dh, auth: j.keys!.auth,
  })
  if (error) throw error
}

/** Laat de server direct meldingen versturen (in plaats van te wachten op de minuut-tik). */
export const flush = () => sb.functions.invoke('tick').catch(() => {})

export async function logout() {
  if (!native && pushSupported) {
    const reg = await navigator.serviceWorker.getRegistration().catch(() => undefined)
    const sub = await reg?.pushManager.getSubscription().catch(() => null)
    if (sub) {
      await sub.unsubscribe().catch(() => false)
      await sb.from('push_subscriptions').delete().eq('endpoint', sub.endpoint)
    }
  }
  await sb.auth.signOut({ scope: 'local' })
}
