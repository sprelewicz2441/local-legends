import { beforeEach, describe, expect, it } from 'vitest'
import { clearSession, loadSession, saveSession } from './session'

const s = { code: 'ABCD', player_id: 'p1', token: 't', name: 'Dev', is_host: false }

describe('session storage', () => {
  beforeEach(() => localStorage.clear())
  it('round-trips a session by room code, case-insensitively', () => {
    saveSession(s)
    expect(loadSession('abcd')).toEqual(s)
  })
  it('returns null when missing, corrupt or cleared', () => {
    expect(loadSession('ZZZZ')).toBeNull()
    localStorage.setItem('ll:room:BAD1', '{nope')
    expect(loadSession('BAD1')).toBeNull()
    saveSession(s); clearSession('ABCD')
    expect(loadSession('ABCD')).toBeNull()
  })
})
