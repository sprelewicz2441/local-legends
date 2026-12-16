import { beforeEach, describe, expect, it } from 'vitest'
import { countdown, dayBefore, loadDaily, localStreak, recordDaily, saveDaily } from './daily'

beforeEach(() => localStorage.clear())

describe('daily streak on this device', () => {
  it('steps back one calendar day, across month and year ends', () => {
    expect(dayBefore('2026-12-16')).toBe('2026-12-15')
    expect(dayBefore('2027-01-01')).toBe('2026-12-31')
    expect(dayBefore('2026-03-01')).toBe('2026-02-28')
  })
  it('counts consecutive days, ignores a repeat, and restarts after a gap', () => {
    expect(recordDaily('buffalo', '2026-12-15')).toBe(1)
    expect(recordDaily('buffalo', '2026-12-15')).toBe(1)
    expect(recordDaily('buffalo', '2026-12-16')).toBe(2)
    expect(recordDaily('buffalo', '2026-12-17')).toBe(3)
    expect(recordDaily('buffalo', '2026-12-20')).toBe(1)
  })
  it('keeps a streak alive through today, and drops it after a missed day', () => {
    recordDaily('buffalo', '2026-12-16')
    expect(localStreak('buffalo', '2026-12-16')).toBe(1)
    expect(localStreak('buffalo', '2026-12-17')).toBe(1) // played yesterday, today still to play
    expect(localStreak('buffalo', '2026-12-18')).toBe(0)
  })
  it('keeps each city separate', () => {
    recordDaily('buffalo', '2026-12-16')
    expect(localStreak('rochester', '2026-12-16')).toBe(0)
  })
})

describe('daily run memory', () => {
  it('only remembers today’s run', () => {
    saveDaily('buffalo', { date: '2026-12-16', id: 7, token: 't' })
    expect(loadDaily('buffalo', '2026-12-16')).toMatchObject({ id: 7 })
    expect(loadDaily('buffalo', '2026-12-17')).toBeNull()
  })
})

describe('countdown', () => {
  it('formats hours, minutes and seconds', () => {
    expect(countdown(5 * 3600_000 + 23 * 60_000 + 9_000)).toBe('5:23:09')
    expect(countdown(-5)).toBe('0:00:00')
  })
})
