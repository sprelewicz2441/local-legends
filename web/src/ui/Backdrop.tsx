import { useMemo } from 'react'

// A painted night scene behind every screen: stars, a moon, and the Buffalo skyline in two layers (the way a console
// title screen sets its scene). Pure SVG/CSS, no images. Everything is drawn from a fixed seed, so it never changes
// between renders.

const W = 1600
const H = 260

function rng(seed: number) {
  let s = seed
  return () => (s = (s * 1664525 + 1013904223) % 4294967296) / 4294967296
}

/** A row of plain buildings of varying height, as one path. */
function blocks(seed: number, minH: number, maxH: number, minW: number, maxW: number) {
  const r = rng(seed)
  let x = -20
  let d = ''
  while (x < W + 20) {
    const w = minW + r() * (maxW - minW)
    const h = minH + r() * (maxH - minH)
    d += `M${x.toFixed(1)} ${H}V${(H - h).toFixed(1)}h${w.toFixed(1)}V${H}Z`
    x += w - 2 + r() * 6
  }
  return d
}

/** A stepped art-deco tower: each step is [half width, height]. */
function tower(cx: number, steps: [number, number][]) {
  return steps.map(([hw, h]) => `M${cx - hw} ${H}V${H - h}h${hw * 2}V${H}Z`).join('')
}

// Buffalo's skyline: City Hall, with the Rand, Electric Tower and Liberty buildings around it. Phones see the middle of the
// scene (City Hall centred); wide screens see all of it, with City Hall moved clear of the centred menu.
const landmarks = (cityHall: number, rand: number, electric: number, liberty: number, extra: number) =>
  tower(cityHall, [[78, 84], [36, 152], [26, 182], [17, 208], [9, 224], [1.6, 248]]) +
  tower(rand, [[38, 122], [27, 152], [17, 172], [8, 184]]) +
  tower(electric, [[36, 112], [25, 152], [18, 176], [10, 196], [5, 212], [1.2, 230]]) +
  tower(liberty, [[42, 104], [29, 140], [15, 162], [6, 172]]) +
  tower(extra, [[30, 96], [20, 124], [10, 140]])

const FAR = blocks(7, 40, 120, 22, 46)
const FILL = blocks(21, 26, 84, 26, 58)
const NARROW = FILL + landmarks(800, 560, 1040, 380, 1250)
const WIDE = FILL + landmarks(1130, 400, 1370, 190, 1500)

function starShadows(count: number, seed: number) {
  const r = rng(seed)
  return Array.from({ length: count }, () => `${(r() * 100).toFixed(1)}vw ${(r() * 62).toFixed(1)}vh 0 ${r() > 0.85 ? 1 : 0}px rgba(255,255,255,${(0.35 + r() * 0.55).toFixed(2)})`).join(',')
}

function Sky({ id, near, className }: { id: string; near: string; className: string }) {
  return (
    <svg className={`bd-sky ${className}`} viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="xMidYMax slice">
      <defs>
        <pattern id={`${id}-win`} width="11" height="15" patternUnits="userSpaceOnUse"><rect x="4" y="5" width="3" height="5" fill="#ffd36b" /></pattern>
        {/* Noise decides which windows are lit, so the city looks lived in rather than gridded. */}
        <filter id={`${id}-lit`} x="0" y="0" width="100%" height="100%">
          <feTurbulence type="fractalNoise" baseFrequency=".3" numOctaves="1" seed="4" result="n" />
          <feColorMatrix in="n" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 9 -4.7" result="m" />
          <feComposite in="SourceGraphic" in2="m" operator="in" />
        </filter>
        <clipPath id={`${id}-clip`}><path d={near} /></clipPath>
      </defs>
      <path className="bd-far" d={FAR} />
      <path className="bd-near" d={near} />
      <g clipPath={`url(#${id}-clip)`}><g className="bd-lit"><rect width={W} height={H} opacity=".55" fill={`url(#${id}-win)`} filter={`url(#${id}-lit)`} /></g></g>
    </svg>
  )
}

export function Backdrop() {
  const a = useMemo(() => starShadows(46, 3), [])
  const b = useMemo(() => starShadows(34, 9), [])
  return (
    <div className="backdrop" aria-hidden>
      <i className="bd-stars bd-a" style={{ boxShadow: a }} />
      <i className="bd-stars bd-b" style={{ boxShadow: b }} />
      <i className="bd-moon" />
      <i className="bd-glow" />
      <Sky id="bdn" near={NARROW} className="bd-narrow" />
      <Sky id="bdw" near={WIDE} className="bd-wide" />
    </div>
  )
}
