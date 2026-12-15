import { describe, expect, it } from 'vitest'
import { titleFor } from './pageTitle'

describe('titleFor', () => {
  it('names the city and the screen', () => {
    expect(titleFor('/buffalo', 'Buffalo, NY')).toBe('Local Legends: Buffalo Trivia for People Who Live Here')
    expect(titleFor('/buffalo/solo', 'Buffalo, NY')).toContain('Solo Buffalo Trivia')
    expect(titleFor('/buffalo/challenge', 'Buffalo, NY')).toContain('Challenge a Friend')
    expect(titleFor('/buffalo/c/abc', 'Buffalo, NY')).toBe('Challenge match | Buffalo | Local Legends')
    expect(titleFor('/buffalo/tv/ABCD', 'Buffalo, NY')).toContain('big screen')
  })
  it('falls back to the home title for unknown screens', () => {
    expect(titleFor('/buffalo/whatever', 'Buffalo, NY')).toContain('Trivia for People Who Live Here')
  })
})
