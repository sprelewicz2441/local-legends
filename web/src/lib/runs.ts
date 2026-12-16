import type { Challenge, RunView } from './types'

/** Where a run belongs, so the player can resume it and we know where "done" leads. */
export interface SavedRun { id: number; token: string; back: string }
const key = (id: number | string) => `ll:run:${id}`

export function saveRun(r: SavedRun) { try { localStorage.setItem(key(r.id), JSON.stringify(r)) } catch { /* ignore */ } }
export function loadRun(id: number | string): SavedRun | null {
  try { return JSON.parse(localStorage.getItem(key(id)) ?? 'null') } catch { return null }
}

// Personal best for Solo games, kept on the device (and shown for signed-in people from the server too). Classic and
// timed runs are scored on different scales, so each has its own best (timed: one per time limit).
export interface Best { score: number; correct: number; total: number }
/** `limit` is the time limit in seconds for timed runs, or null/undefined for a classic run. */
const bestKey = (city: string, limit?: number | null) => `ll:solo-best:${city}${limit ? `:timed:${limit}` : ''}`
export function loadBest(city: string, limit?: number | null): Best | null {
  try { return JSON.parse(localStorage.getItem(bestKey(city, limit)) ?? 'null') } catch { return null }
}
/** Saves the result if it beats the stored best. Returns whether it did. */
export function recordBest(city: string, run: RunView): boolean {
  const s = run.summary
  if (!s) return false
  const limit = s.timed ? s.time_limit_s : null
  const best = loadBest(city, limit)
  if (best && best.score >= s.score) return false
  try { localStorage.setItem(bestKey(city, limit), JSON.stringify({ score: s.score, correct: s.correct_count, total: s.total } satisfies Best)) } catch { /* ignore */ }
  return true
}

// The settings of the last Solo game, so "Play again" can start the same game in one tap.
const lastKey = (city: string) => `ll:solo-last:${city}`
export function saveLastSolo(city: string, settings: Record<string, unknown>) { try { localStorage.setItem(lastKey(city), JSON.stringify(settings)) } catch { /* ignore */ } }
export function loadLastSolo(city: string): Record<string, unknown> | null {
  try { return JSON.parse(localStorage.getItem(lastKey(city)) ?? 'null') } catch { return null }
}

/** Opens the phone's share sheet (text, WhatsApp, anything), or copies the link where that isn't available. */
export async function shareLink(url: string, text: string): Promise<'shared' | 'copied' | 'failed'> {
  try {
    if (navigator.share) { await navigator.share({ title: 'Local Legends', text, url }); return 'shared' }
  } catch (e) {
    if ((e as Error).name === 'AbortError') return 'failed'
  }
  try { await navigator.clipboard.writeText(url); return 'copied' } catch { return 'failed' }
}

/** A link that opens the Messages app with the invite already written (works on iPhone and Android). */
export const smsLink = (text: string, url: string) => `sms:?&body=${encodeURIComponent(`${text} ${url}`)}`
export const mailLink = (text: string, url: string) => `mailto:?subject=${encodeURIComponent('Trivia challenge')}&body=${encodeURIComponent(`${text}\n\n${url}`)}`
export async function copyLink(url: string): Promise<boolean> {
  try { await navigator.clipboard.writeText(url); return true } catch { return false }
}

export type { Challenge }
