/** Circular countdown. Turns red and pulses in the last 3 seconds. */
export function CountdownRing({ remainingMs, totalMs, size = 96 }: { remainingMs: number; totalMs: number; size?: number }) {
  const progress = totalMs > 0 ? Math.min(1, remainingMs / totalMs) : 0
  const seconds = Math.ceil(remainingMs / 1000)
  const low = remainingMs > 0 && remainingMs <= 3000
  return (
    <div
      className={`ring${low ? ' low' : ''}`}
      role="timer"
      aria-label={`${seconds} seconds left`}
      style={{ ['--p' as string]: progress, width: size, height: size }}
    >
      <b style={{ fontSize: size * 0.36 }}>{seconds}</b>
    </div>
  )
}
