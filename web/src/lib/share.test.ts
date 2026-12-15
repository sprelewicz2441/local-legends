import { describe, expect, it } from 'vitest'
import { emojiGrid, inviteUrl, joinUrl, partyShare, shareUrl, soloShare, winShare } from './share'

const city = { slug: 'buffalo', name: 'Buffalo, NY' }
const answers = (s: string) => s.split('').map((c) => ({ correct: c === 'y' }))
const summary = (over = {}) => ({ score: 1240, correct_count: 7, total: 10, total_ms: 0, answers: answers('yyynyyynyy') as never, ...over })

describe('share messages', () => {
  it('makes a Wordle-style grid, ten to a row', () => {
    expect(emojiGrid(answers('yn'))).toBe('🟩🟥')
    expect(emojiGrid(answers('y'.repeat(12)))).toBe('🟩'.repeat(10) + '\n' + '🟩'.repeat(2))
  })

  it('builds the solo card text and a tagged result link', () => {
    const { text, url } = soloShare(city, summary())
    expect(text).toContain('Local Legends · Buffalo')
    expect(text).toContain('🟩🟩🟩🟥🟩🟩🟩🟥🟩🟩')
    expect(text).toContain('7/10 · 1,240 pts')
    const u = new URL(url)
    expect(u.pathname).toBe('/buffalo/share')
    expect(Object.fromEntries(u.searchParams)).toMatchObject({ k: 'solo', s: '1240', c: '7', t: '10', ref: 'share-solo' })
  })

  it('describes a timed run by its clock', () => {
    const { text, url } = soloShare(city, summary({ timed: true, time_limit_s: 120, correct_count: 12, total: 15 }))
    expect(text).toContain('⏱ 2:00 · 12 right')
    expect(new URL(url).searchParams.get('l')).toBe('120')
  })

  it('words a party win and a lower finish differently', () => {
    expect(partyShare(city, 1, 8, 1240).text).toContain('I won a Buffalo trivia party')
    expect(partyShare(city, 3, 8, 900).text).toContain('#3 of 8')
    expect(new URL(partyShare(city, 1, 8, 1240).url).searchParams.get('ref')).toBe('share-party')
  })

  it('shares a match win with the score', () => {
    const m = winShare(city, { your_wins: 2, their_wins: 1 }, 'Maya')
    expect(m.text).toContain('I beat Maya 2–1')
    expect(new URL(m.url).searchParams.get('k')).toBe('win')
  })

  it('tags invites and join links', () => {
    expect(inviteUrl('buffalo', 'abc')).toMatch(/\/buffalo\/c\/abc\?ref=invite$/)
    expect(joinUrl('buffalo', 'ABCD')).toMatch(/\/buffalo\/join\/ABCD\?ref=party-join$/)
    expect(shareUrl('buffalo', 'win', { w: 2, l: undefined })).not.toContain('l=')
  })
})
