/**
 * Draws the brand images (social card, app icons) with the same canvas code as the share cards: the gold crest,
 * Cinzel, and the night skyline. Run in the dev server's browser tab (see tools/README.md); the PNGs are then saved
 * into public/. Not part of the app bundle.
 */
import { paintNight } from '../src/lib/shareCard'

const CREST = {
  outer: new Path2D('M32 3 61 32 32 61 3 32Z'),
  inner: new Path2D('M32 10 54 32 32 54 10 32Z'),
  star: new Path2D('M32 15 36.2 27.8 49 32 36.2 36.2 32 49 27.8 36.2 15 32 27.8 27.8Z'),
}
const goldGradient = (g: CanvasRenderingContext2D, y0: number, y1: number) => {
  const gr = g.createLinearGradient(0, y0, 0, y1)
  gr.addColorStop(0, '#fff1b8'); gr.addColorStop(0.5, '#ffc83d'); gr.addColorStop(1, '#b9821c')
  return gr
}

/** The crest (same shapes as ui/Wordmark.tsx), centred at cx, cy. `bold` drops the fine rings so it holds up at favicon size. */
function crest(g: CanvasRenderingContext2D, cx: number, cy: number, size: number, bold = false) {
  g.save()
  g.translate(cx - size / 2, cy - size / 2); g.scale(size / 64, size / 64)
  const gold = goldGradient(g, 0, 64)
  if (!bold) { g.strokeStyle = gold; g.lineWidth = 2.2; g.stroke(CREST.outer) }
  g.fillStyle = '#0d1b4a'; g.fill(CREST.inner)
  g.strokeStyle = gold; g.lineWidth = bold ? 3 : 1; g.stroke(CREST.inner)
  g.fillStyle = gold; g.fill(CREST.star)
  g.fillStyle = '#060a1a'; g.beginPath(); g.arc(32, 32, 2.6, 0, Math.PI * 2); g.fill()
  if (!bold) {
    g.fillStyle = gold
    for (const [x, y] of [[32, 3], [32, 61], [3, 32], [61, 32]]) { g.beginPath(); g.arc(x, y, 1.8, 0, Math.PI * 2); g.fill() }
  }
  g.restore()
}

/** An app icon: navy tile, centred crest. `rounded` for favicons; PWA and Apple icons are full-bleed squares. */
export function icon(size: number, { rounded = false, bold = false, scale = 0.64 } = {}): HTMLCanvasElement {
  const c = document.createElement('canvas'); c.width = c.height = size
  const g = c.getContext('2d')!
  const bg = g.createLinearGradient(0, 0, 0, size)
  bg.addColorStop(0, '#16275e'); bg.addColorStop(1, '#0a1230')
  g.fillStyle = bg
  if (rounded) { g.beginPath(); g.roundRect(0, 0, size, size, size * 0.22); g.fill() } else g.fillRect(0, 0, size, size)
  crest(g, size / 2, size / 2, size * scale, bold)
  return c
}

/** The 1200×630 social card for the home page and anything without a better picture. */
export async function homeCard(): Promise<HTMLCanvasElement> {
  const c = document.createElement('canvas'); c.width = 1200; c.height = 630
  const g = c.getContext('2d')!
  await Promise.all([document.fonts.load('800 80px Cinzel'), document.fonts.load('600 30px Cinzel'), document.fonts.load('600 30px "Chakra Petch"')])
  const title = '"Cinzel", Georgia, serif', hud = '"Chakra Petch", system-ui, sans-serif'
  paintNight(g)
  g.textAlign = 'center'

  crest(g, 600, 112, 112)
  g.fillStyle = goldGradient(g, 215, 305); g.font = `800 104px ${title}`
  g.fillText('LOCAL LEGENDS', 600, 300)

  // ornamental rule with a diamond, as on the title screen
  const rule = goldGradient(g, 330, 345)
  g.strokeStyle = rule; g.lineWidth = 2
  g.beginPath(); g.moveTo(330, 338); g.lineTo(560, 338); g.moveTo(640, 338); g.lineTo(870, 338); g.stroke()
  g.fillStyle = rule; g.beginPath(); g.moveTo(600, 324); g.lineTo(614, 338); g.lineTo(600, 352); g.lineTo(586, 338); g.closePath(); g.fill()

  g.fillStyle = '#ffffff'; g.font = `600 40px ${hud}`
  g.fillText('Trivia for the people who live there.', 600, 415)

  const chips = ['DAILY', 'PARTY', 'SOLO', 'CHALLENGE']
  g.font = `600 24px ${hud}`
  const w = chips.map((t) => g.measureText(t).width + 56), gap = 18
  let x = 600 - (w.reduce((a, b) => a + b, 0) + gap * (chips.length - 1)) / 2
  chips.forEach((t, i) => {
    g.strokeStyle = 'rgba(255,200,61,.7)'; g.lineWidth = 2
    g.beginPath(); g.roundRect(x, 462, w[i], 52, 26); g.stroke()
    g.fillStyle = '#ffd96a'; g.fillText(t, x + w[i] / 2, 497)
    x += w[i] + gap
  })
  g.fillStyle = '#c9d4ff'; g.font = `600 26px ${hud}`
  g.fillText('locallegends.fun', 600, 596)
  return c
}
