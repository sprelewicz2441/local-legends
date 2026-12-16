import type { RunView } from './types'

/** What this device remembers about the daily: today's run (so one try per day) and the day-streak. All on the device. */
interface Saved { date: string; id: number; token: string; done?: boolean }
const key = (city: string) => `ll:daily:${city}`
const streakKey = (city: string) => `ll:daily-streak:${city}`

export function loadDaily(city: string, date: string): Saved | null {
  try {
    const s = JSON.parse(localStorage.getItem(key(city)) ?? 'null') as Saved | null
    return s && s.date === date ? s : null
  } catch { return null }
}
export function saveDaily(city: string, s: Saved) { try { localStorage.setItem(key(city), JSON.stringify(s)) } catch { /* ignore */ } }

/** The day before an ISO date (YYYY-MM-DD). */
export function dayBefore(iso: string): string {
  const d = new Date(`${iso}T00:00:00Z`)
  d.setUTCDate(d.getUTCDate() - 1)
  return d.toISOString().slice(0, 10)
}

/** Records a finished daily and returns the streak: consecutive days played on this device. */
export function recordDaily(city: string, date: string): number {
  try {
    const prev = JSON.parse(localStorage.getItem(streakKey(city)) ?? 'null') as { last: string; count: number } | null
    if (prev?.last === date) return prev.count
    const count = prev && prev.last === dayBefore(date) ? prev.count + 1 : 1
    localStorage.setItem(streakKey(city), JSON.stringify({ last: date, count }))
    return count
  } catch { return 1 }
}

/** The streak still alive today (played today or yesterday), or 0. */
export function localStreak(city: string, today: string): number {
  try {
    const s = JSON.parse(localStorage.getItem(streakKey(city)) ?? 'null') as { last: string; count: number } | null
    return s && (s.last === today || s.last === dayBefore(today)) ? s.count : 0
  } catch { return 0 }
}

/** "5:23:10" until a server-time deadline. */
export function countdown(ms: number): string {
  const s = Math.max(0, Math.floor(ms / 1000))
  return `${Math.floor(s / 3600)}:${String(Math.floor((s % 3600) / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`
}

export type { RunView }
