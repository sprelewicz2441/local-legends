// Console-style sound effects, synthesized live with the Web Audio API (no audio files to load or license).
// Browsers only allow sound after a tap or key press, so the audio engine starts on the first one; before that, play() is a no-op.

export type Sound =
  | 'move' | 'select' | 'confirm' | 'back' | 'swoosh' | 'toggle'
  | 'start' | 'correct' | 'wrong' | 'tick' | 'timesup' | 'win' | 'lose'

const KEY = 'll:sound'
const AudioCtor: typeof AudioContext | undefined =
  typeof window === 'undefined' ? undefined : window.AudioContext ?? (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext

let ctx: AudioContext | null = null
let master: GainNode | null = null
let noise: AudioBuffer | null = null
let enabled = (() => { try { return localStorage.getItem(KEY) !== 'off' } catch { return true } })()
const listeners = new Set<() => void>()
const lastPlayed = new Map<Sound, number>()

export const soundEnabled = () => enabled
export function setSoundEnabled(on: boolean) {
  enabled = on
  try { localStorage.setItem(KEY, on ? 'on' : 'off') } catch { /* ignore */ }
  listeners.forEach((l) => l())
  if (on) play('toggle')
}
export function subscribeSound(l: () => void) { listeners.add(l); return () => { listeners.delete(l) } }

function engine(): AudioContext | null {
  if (!AudioCtor) return null
  if (!ctx) {
    try {
      ctx = new AudioCtor()
      master = ctx.createGain()
      master.gain.value = 0.55
      const comp = ctx.createDynamicsCompressor()
      master.connect(comp); comp.connect(ctx.destination)
    } catch { ctx = null; return null }
  }
  return ctx
}

/** Call from a tap or key press so the browser lets us make sound. */
export function unlockAudio() {
  const c = engine()
  if (c && c.state === 'suspended') void c.resume().catch(() => undefined)
}

if (typeof window !== 'undefined') {
  const once = () => { unlockAudio(); window.removeEventListener('pointerdown', once); window.removeEventListener('keydown', once) }
  window.addEventListener('pointerdown', once, { passive: true })
  window.addEventListener('keydown', once)
}

interface Note { f: number; t?: number; d: number; type?: OscillatorType; g?: number; to?: number }

function notes(c: AudioContext, at: number, list: Note[]) {
  for (const n of list) {
    const start = at + (n.t ?? 0)
    const osc = c.createOscillator()
    const gain = c.createGain()
    osc.type = n.type ?? 'sine'
    osc.frequency.setValueAtTime(n.f, start)
    if (n.to) osc.frequency.exponentialRampToValueAtTime(n.to, start + n.d)
    const peak = n.g ?? 0.3
    gain.gain.setValueAtTime(0.0001, start)
    gain.gain.exponentialRampToValueAtTime(peak, start + 0.008)
    gain.gain.exponentialRampToValueAtTime(0.0001, start + n.d)
    osc.connect(gain); gain.connect(master!)
    osc.start(start); osc.stop(start + n.d + 0.02)
  }
}

/** A filtered noise burst whose pitch sweeps, for the "swoosh". */
function whoosh(c: AudioContext, at: number, from: number, to: number, d: number, peak: number) {
  if (!noise) {
    noise = c.createBuffer(1, c.sampleRate * 0.5, c.sampleRate)
    const data = noise.getChannelData(0)
    for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1
  }
  const src = c.createBufferSource()
  src.buffer = noise
  const filter = c.createBiquadFilter()
  filter.type = 'bandpass'; filter.Q.value = 1.2
  filter.frequency.setValueAtTime(from, at)
  filter.frequency.exponentialRampToValueAtTime(to, at + d)
  const gain = c.createGain()
  gain.gain.setValueAtTime(0.0001, at)
  gain.gain.exponentialRampToValueAtTime(peak, at + d * 0.35)
  gain.gain.exponentialRampToValueAtTime(0.0001, at + d)
  src.connect(filter); filter.connect(gain); gain.connect(master!)
  src.start(at); src.stop(at + d + 0.02)
}

const RECIPES: Record<Sound, (c: AudioContext, t: number) => void> = {
  // Moving the cursor between options: a short soft blip.
  move: (c, t) => notes(c, t, [{ f: 660, d: 0.05, type: 'triangle', g: 0.16 }]),
  // Changing a value / ticking a box.
  select: (c, t) => notes(c, t, [{ f: 520, d: 0.06, type: 'triangle', g: 0.22 }, { f: 780, t: 0.05, d: 0.07, type: 'triangle', g: 0.22 }]),
  toggle: (c, t) => notes(c, t, [{ f: 880, d: 0.06, type: 'sine', g: 0.2 }, { f: 1175, t: 0.06, d: 0.09, type: 'sine', g: 0.2 }]),
  // A: confirm, a bright two-note "ding-ding".
  confirm: (c, t) => notes(c, t, [
    { f: 784, d: 0.09, type: 'square', g: 0.12 }, { f: 1175, t: 0.08, d: 0.2, type: 'square', g: 0.12 },
    { f: 784, d: 0.09, type: 'sine', g: 0.25 }, { f: 1175, t: 0.08, d: 0.22, type: 'sine', g: 0.25 },
  ]),
  // B: back, a quick falling blip.
  back: (c, t) => notes(c, t, [{ f: 520, to: 300, d: 0.13, type: 'triangle', g: 0.25 }]),
  // Screen change.
  swoosh: (c, t) => whoosh(c, t, 500, 3800, 0.22, 0.32),
  // Starting a game: swoosh into a rising chord.
  start: (c, t) => {
    whoosh(c, t, 300, 4200, 0.3, 0.35)
    notes(c, t + 0.12, [{ f: 523, d: 0.5, g: 0.18, type: 'triangle' }, { f: 659, t: 0.07, d: 0.45, g: 0.18, type: 'triangle' }, { f: 784, t: 0.14, d: 0.4, g: 0.18, type: 'triangle' }, { f: 1047, t: 0.21, d: 0.55, g: 0.2, type: 'triangle' }])
  },
  correct: (c, t) => notes(c, t, [{ f: 659, d: 0.1, g: 0.28 }, { f: 880, t: 0.09, d: 0.1, g: 0.28 }, { f: 1319, t: 0.18, d: 0.3, g: 0.3 }, { f: 1319, t: 0.18, d: 0.3, type: 'square', g: 0.05 }]),
  wrong: (c, t) => notes(c, t, [{ f: 220, to: 110, d: 0.3, type: 'sawtooth', g: 0.2 }, { f: 165, to: 90, t: 0.02, d: 0.3, type: 'square', g: 0.1 }]),
  tick: (c, t) => notes(c, t, [{ f: 1200, d: 0.03, type: 'square', g: 0.1 }]),
  timesup: (c, t) => notes(c, t, [{ f: 330, d: 0.18, type: 'square', g: 0.14 }, { f: 330, t: 0.22, d: 0.18, type: 'square', g: 0.14 }, { f: 220, t: 0.44, d: 0.4, type: 'sawtooth', g: 0.16 }]),
  // Victory fanfare.
  win: (c, t) => notes(c, t, [
    { f: 523, d: 0.14, type: 'square', g: 0.12 }, { f: 659, t: 0.14, d: 0.14, type: 'square', g: 0.12 }, { f: 784, t: 0.28, d: 0.14, type: 'square', g: 0.12 },
    { f: 1047, t: 0.42, d: 0.6, type: 'square', g: 0.14 }, { f: 784, t: 0.42, d: 0.6, type: 'triangle', g: 0.2 }, { f: 1319, t: 0.6, d: 0.7, type: 'triangle', g: 0.2 },
  ]),
  lose: (c, t) => notes(c, t, [{ f: 392, d: 0.2, type: 'triangle', g: 0.22 }, { f: 349, t: 0.2, d: 0.2, type: 'triangle', g: 0.22 }, { f: 294, t: 0.4, d: 0.5, type: 'triangle', g: 0.22 }]),
}

export function play(sound: Sound) {
  if (!enabled) return
  const c = engine()
  if (!c || c.state !== 'running') return
  const now = performance.now()
  if (now - (lastPlayed.get(sound) ?? 0) < 45) return // never machine-gun the same sound
  lastPlayed.set(sound, now)
  try { RECIPES[sound](c, c.currentTime + 0.005) } catch { /* sound is never worth breaking the game */ }
}
