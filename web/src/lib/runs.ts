import type { Challenge, RunView } from './types'

/** Where a run belongs, so the player can resume it and we know where "done" leads. */
export interface SavedRun { id: number; token: string; back: string }
const key = (id: number | string) => `ll:run:${id}`

export function saveRun(r: SavedRun) { try { localStorage.setItem(key(r.id), JSON.stringify(r)) } catch { /* ignore */ } }
export function loadRun(id: number | string): SavedRun | null {
  try { return JSON.parse(localStorage.getItem(key(id)) ?? 'null') } catch { return null }
}

// Personal best for Solo games, kept on the device (and shown for signed-in people from the server too).
export interface Best { score: number; correct: number; total: number }
const bestKey = (city: string) => `ll:solo-best:${city}`
export function loadBest(city: string): Best | null {
  try { return JSON.parse(localStorage.getItem(bestKey(city)) ?? 'null') } catch { return null }
}
/** Saves the result if it beats the stored best. Returns whether it did. */
export function recordBest(city: string, run: RunView): boolean {
  const s = run.summary
  if (!s) return false
  const best = loadBest(city)
  if (best && best.score >= s.score) return false
  try { localStorage.setItem(bestKey(city), JSON.stringify({ score: s.score, correct: s.correct_count, total: s.total } satisfies Best)) } catch { /* ignore */ }
  return true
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

export type { Challenge }
