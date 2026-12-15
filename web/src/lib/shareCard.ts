/** Draws a 1200×630 result card on a canvas: the same look as the game (night skyline, gold title) in an image people can post. */
export interface CardSpec {
  place: string          // "Buffalo"
  eyebrow: string        // "FINAL SCORE", "MATCH WON"
  big: string            // "1,240"
  line: string           // "7 of 10 right"
  grid?: boolean[]       // right/wrong squares
}

function rng(seed: number) { return () => { seed = (seed * 1664525 + 1013904223) % 4294967296; return seed / 4294967296 } }

export async function drawCard(spec: CardSpec): Promise<HTMLCanvasElement | null> {
  const canvas = document.createElement('canvas')
  canvas.width = 1200; canvas.height = 630
  const g = canvas.getContext('2d')
  if (!g) return null
  try { await Promise.all([document.fonts.load('800 80px Cinzel'), document.fonts.load('700 30px "Chakra Petch"')]) } catch { /* fall back to system fonts */ }
  const title = '"Cinzel", Georgia, serif'
  const hud = '"Chakra Petch", system-ui, sans-serif'

  const sky = g.createLinearGradient(0, 0, 0, 630)
  sky.addColorStop(0, '#060c24'); sky.addColorStop(0.65, '#10204f'); sky.addColorStop(1, '#3a2a55')
  g.fillStyle = sky; g.fillRect(0, 0, 1200, 630)

  const r = rng(7)
  g.fillStyle = '#ffffff'
  for (let i = 0; i < 90; i++) { g.globalAlpha = 0.25 + r() * 0.6; g.fillRect(r() * 1200, r() * 380, 1.6, 1.6) }
  g.globalAlpha = 1

  g.fillStyle = '#f3ecd2'; g.beginPath(); g.arc(1030, 120, 46, 0, Math.PI * 2); g.fill()
  g.fillStyle = 'rgba(160,150,120,.35)'
  for (const [x, y, rad] of [[1015, 108, 9], [1045, 135, 7], [1038, 100, 5]] as const) { g.beginPath(); g.arc(x, y, rad, 0, Math.PI * 2); g.fill() }

  // Skyline: dark towers with a few lit windows.
  const towers = rng(21)
  let x = -10
  while (x < 1210) {
    const w = 40 + towers() * 70, h = 90 + towers() * 190
    g.fillStyle = '#070d22'; g.fillRect(x, 630 - h, w, h)
    for (let wy = 630 - h + 14; wy < 620; wy += 22) for (let wx = x + 8; wx < x + w - 8; wx += 16) {
      if (towers() > 0.82) { g.fillStyle = 'rgba(255,200,61,.75)'; g.fillRect(wx, wy, 6, 9) }
    }
    x += w + 2 + towers() * 8
  }
  const fade = g.createLinearGradient(0, 120, 0, 630)
  fade.addColorStop(0, 'rgba(6,12,36,.0)'); fade.addColorStop(0.45, 'rgba(6,12,36,.72)'); fade.addColorStop(1, 'rgba(6,12,36,.85)')
  g.fillStyle = fade; g.fillRect(0, 120, 1200, 510)

  g.textAlign = 'center'
  const gold = g.createLinearGradient(0, 40, 0, 110)
  gold.addColorStop(0, '#ffe58a'); gold.addColorStop(1, '#d99a1f')
  g.fillStyle = gold; g.font = `800 54px ${title}`
  g.fillText('LOCAL LEGENDS', 600, 92)
  g.fillStyle = '#9fb0e6'; g.font = `600 24px ${hud}`
  g.fillText(`${spec.place.toUpperCase()} TRIVIA`, 600, 132)

  g.fillStyle = '#9fb0e6'; g.font = `600 26px ${hud}`
  g.fillText(spec.eyebrow.toUpperCase(), 600, 215)
  const goldBig = g.createLinearGradient(0, 240, 0, 350)
  goldBig.addColorStop(0, '#ffe58a'); goldBig.addColorStop(1, '#d99a1f')
  g.fillStyle = goldBig; g.font = `800 150px ${title}`
  g.fillText(spec.big, 600, 350)
  g.fillStyle = '#ffffff'; g.font = `600 34px ${hud}`
  g.fillText(spec.line, 600, 405)

  if (spec.grid?.length) {
    const cells = spec.grid.slice(0, 30), perRow = Math.min(cells.length, 10), size = 38, gap = 8
    const rowW = perRow * size + (perRow - 1) * gap
    cells.forEach((ok, i) => {
      const cx = 600 - rowW / 2 + (i % 10) * (size + gap), cy = 440 + Math.floor(i / 10) * (size + gap)
      g.fillStyle = ok ? '#2ecc71' : '#e5484d'
      g.beginPath(); g.roundRect(cx, cy, size, size, 8); g.fill()
    })
  }
  g.fillStyle = '#c9d4ff'; g.font = `600 26px ${hud}`
  g.fillText('locallegends.fun', 600, 600)
  return canvas
}

/** Saves the card: the phone's share sheet with the image where supported, otherwise a download. */
export async function saveCard(spec: CardSpec, filename = 'local-legends.png'): Promise<'shared' | 'saved' | 'failed'> {
  const canvas = await drawCard(spec)
  if (!canvas) return 'failed'
  const blob: Blob | null = await new Promise((res) => canvas.toBlob(res, 'image/png'))
  if (!blob) return 'failed'
  const file = new File([blob], filename, { type: 'image/png' })
  try {
    if (navigator.canShare?.({ files: [file] })) { await navigator.share({ files: [file], title: 'Local Legends' }); return 'shared' }
  } catch (e) { if ((e as Error).name === 'AbortError') return 'failed' }
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob); a.download = filename
  document.body.appendChild(a); a.click(); a.remove()
  setTimeout(() => URL.revokeObjectURL(a.href), 2000)
  return 'saved'
}
