import { beforeEach, describe, expect, it } from 'vitest'
import { captureVisitor, visitorInfo } from './visitor'

describe('visitor', () => {
  beforeEach(() => sessionStorage.clear())

  it('remembers the first ?ref= or ?utm_source= tag for the session', () => {
    expect(visitorInfo().source).toBeUndefined()
    captureVisitor('?ref=bills-site')
    captureVisitor('?utm_source=other')
    expect(visitorInfo().source).toBe('bills-site')
  })

  it('falls back to utm_source and always reports a time zone', () => {
    captureVisitor('?utm_source=newsletter')
    expect(visitorInfo()).toMatchObject({ source: 'newsletter', timezone: expect.any(String) })
  })

  it('ignores links with no tag', () => {
    captureVisitor('?foo=bar')
    expect(visitorInfo().source).toBeUndefined()
  })
})
