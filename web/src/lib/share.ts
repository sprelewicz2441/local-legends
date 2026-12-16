import type { CardSpec } from './shareCard'
import type { Challenge, RunSummary } from './types'

/**
 * Everything the share buttons send: the text people paste into a message, and the link that carries it.
 * Every link has a ?ref= tag (share-solo, share-party, share-win, invite), which the visitor tracking already
 * records, so the Metrics page shows which kind of share actually brings people in.
 */
export type ShareKind = 'solo' | 'party' | 'win' | 'daily'

const origin = () => window.location.origin

/** /:city/share?k=…: a tiny landing page, and the address link previews are built from (server: Seo.share_page). */
export function shareUrl(city: string, kind: ShareKind, data: Record<string, number | null | undefined>): string {
  const q = new URLSearchParams({ k: kind })
  for (const [key, value] of Object.entries(data)) if (value != null) q.set(key, String(Math.round(value)))
  q.set('ref', `share-${kind}`)
  return `${origin()}/${city}/share?${q}`
}

/** A challenge invite link, tagged so invites show up as their own source. */
export const inviteUrl = (city: string, token: string) => `${origin()}/${city}/c/${token}?ref=invite`

/** A party join link for the QR code and the phone lobby. */
export const joinUrl = (city: string, code: string) => `${origin()}/${city}/join/${code}?ref=party-join`

const fmt = (n: number) => n.toLocaleString('en-US')
const clock = (s: number) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`

/** 🟩🟥 grid, ten to a row, like a Wordle result. */
export function emojiGrid(answers: Pick<RunSummary['answers'][number], 'correct'>[]): string {
  const cells = answers.map((a) => (a.correct ? '🟩' : '🟥'))
  const rows: string[] = []
  for (let i = 0; i < cells.length; i += 10) rows.push(cells.slice(i, i + 10).join(''))
  return rows.join('\n')
}

export interface ShareMessage { text: string; url: string }

export function soloShare(city: { slug: string; name: string }, s: RunSummary): ShareMessage {
  const place = city.name.split(',')[0]
  const limit = s.timed ? s.time_limit_s ?? 0 : 0
  const headline = limit ? `⏱ ${clock(limit)} · ${s.correct_count} right` : `${s.correct_count}/${s.total}`
  const text = [`Local Legends · ${place}`, emojiGrid(s.answers), `${headline} · ${fmt(s.score)} pts`, 'Think you can beat me?'].join('\n')
  const url = shareUrl(city.slug, 'solo', { s: s.score, c: s.correct_count, t: s.total, l: limit || undefined })
  return { text, url }
}

export function dailyShare(city: { slug: string; name: string }, number: number, s: RunSummary, streak?: number | null): ShareMessage {
  const place = city.name.split(',')[0]
  const tail = [`${s.correct_count}/${s.total}`, `${fmt(s.score)} pts`, streak && streak > 1 ? `🔥 ${streak}` : null].filter(Boolean).join(' · ')
  const text = [`Local Legends Daily #${number} · ${place}`, emojiGrid(s.answers), tail, 'Think you can beat me?'].join('\n')
  return { text, url: shareUrl(city.slug, 'daily', { n: number, s: s.score, c: s.correct_count, t: s.total }) }
}

export function partyShare(city: { slug: string; name: string }, rank: number | null | undefined, players: number, score: number | undefined): ShareMessage {
  const place = city.name.split(',')[0]
  const pts = score != null ? ` with ${fmt(score)} pts` : ''
  const text = rank === 1
    ? `🏆 I won a ${place} trivia party on Local Legends${pts}! ${players} players. Think you can take me?`
    : `🎉 I finished #${rank ?? '?'} of ${players} at a ${place} trivia party on Local Legends${pts}. Next one's yours.`
  return { text, url: shareUrl(city.slug, 'party', { r: rank ?? players, p: players }) }
}

export function winShare(city: { slug: string; name: string }, c: Pick<Challenge, 'your_wins' | 'their_wins'>, them: string): ShareMessage {
  const place = city.name.split(',')[0]
  const mine = c.your_wins ?? 0
  const theirs = c.their_wins ?? 0
  return {
    text: `⚔️ I beat ${them} ${mine}–${theirs} at ${place} trivia on Local Legends. Think you can do better?`,
    url: shareUrl(city.slug, 'win', { w: mine, l: theirs }),
  }
}

export function inviteText(creator: string, place: string) {
  return `${creator} challenged you to ${place.split(',')[0]} trivia on Local Legends. Think you know the city?`
}

/** Opens the phone's share sheet with the text and link, or copies both where that isn't available. */
export async function shareMessage(m: ShareMessage): Promise<'shared' | 'copied' | 'failed'> {
  try {
    if (navigator.share) { await navigator.share({ title: 'Local Legends', text: m.text, url: m.url }); return 'shared' }
  } catch (e) {
    if ((e as Error).name === 'AbortError') return 'failed'
  }
  try { await navigator.clipboard.writeText(`${m.text}\n${m.url}`); return 'copied' } catch { return 'failed' }
}

/** The picture that goes with each message, so pages and the admin gallery build exactly the same thing. */
type Place = { name: string }
const placeName = (c: Place) => c.name.split(',')[0]

export function soloCard(city: Place, s: RunSummary): CardSpec {
  const limit = s.timed ? s.time_limit_s ?? 0 : 0
  return {
    place: placeName(city), eyebrow: limit ? 'Time’s up' : 'Final score', big: fmt(s.score),
    line: limit ? `${s.correct_count} right in ${clock(limit)}` : `${s.correct_count} of ${s.total} right`,
    grid: s.answers.map((a) => a.correct),
  }
}
export const partyCard = (city: Place, rank: number, players: number, score: number): CardSpec => ({
  place: placeName(city), eyebrow: rank === 1 ? 'Party winner' : `Finished #${rank} of ${players}`, big: fmt(score), line: rank === 1 ? 'points · 1st place' : 'points',
})
export const winCard = (city: Place, c: Pick<Challenge, 'your_wins' | 'their_wins'>, them: string): CardSpec => ({
  place: placeName(city), eyebrow: 'Match won', big: `${c.your_wins ?? 0}–${c.their_wins ?? 0}`, line: `I beat ${them}`,
})

export const dailyCard = (city: Place, number: number, s: RunSummary): CardSpec => ({
  place: placeName(city), eyebrow: `Daily #${number}`, big: fmt(s.score), line: `${s.correct_count} of ${s.total} right`, grid: s.answers.map((a) => a.correct),
})
