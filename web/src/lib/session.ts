import type { RoomSession } from './types'

const key = (code: string) => `ll:room:${code.toUpperCase()}`

export function saveSession(s: RoomSession) { localStorage.setItem(key(s.code), JSON.stringify(s)) }
export function clearSession(code: string) { localStorage.removeItem(key(code)) }
export function loadSession(code: string): RoomSession | null {
  try { return JSON.parse(localStorage.getItem(key(code)) ?? 'null') } catch { return null }
}
