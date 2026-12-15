import { beforeEach, describe, expect, it, vi } from 'vitest'

// A tiny fake of the Web Audio API: enough to prove every sound can be built and played without throwing.
function fakeAudio() {
  const param = () => ({ value: 0, setValueAtTime: vi.fn(), exponentialRampToValueAtTime: vi.fn() })
  const node = () => ({ connect: vi.fn(), gain: param(), frequency: param(), Q: { value: 0 }, type: '', start: vi.fn(), stop: vi.fn(), buffer: null as unknown })
  class FakeCtx {
    state = 'running'; currentTime = 0; sampleRate = 8000; destination = {}
    createGain = vi.fn(node); createOscillator = vi.fn(node); createBiquadFilter = vi.fn(node); createBufferSource = vi.fn(node)
    createDynamicsCompressor = vi.fn(node)
    createBuffer = vi.fn(() => ({ getChannelData: () => new Float32Array(4000) }))
    resume = vi.fn(async () => undefined)
  }
  return FakeCtx
}

describe('sfx', () => {
  beforeEach(() => { vi.resetModules(); localStorage.clear() })

  it('builds every sound without throwing', async () => {
    const Ctx = fakeAudio()
    vi.stubGlobal('AudioContext', Ctx)
    Object.assign(window, { AudioContext: Ctx })
    const sfx = await import('./sfx')
    sfx.unlockAudio()
    const all: import('./sfx').Sound[] = ['move', 'select', 'confirm', 'back', 'swoosh', 'toggle', 'start', 'correct', 'wrong', 'tick', 'timesup', 'win', 'lose']
    for (const s of all) expect(() => sfx.play(s)).not.toThrow()
  })

  it('is silent, not broken, without audio support', async () => {
    Object.assign(window, { AudioContext: undefined })
    const sfx = await import('./sfx')
    expect(() => sfx.play('confirm')).not.toThrow()
  })

  it('remembers the mute choice', async () => {
    Object.assign(window, { AudioContext: undefined })
    const sfx = await import('./sfx')
    expect(sfx.soundEnabled()).toBe(true)
    sfx.setSoundEnabled(false)
    expect(localStorage.getItem('ll:sound')).toBe('off')
    vi.resetModules()
    const again = await import('./sfx')
    expect(again.soundEnabled()).toBe(false)
  })
})
