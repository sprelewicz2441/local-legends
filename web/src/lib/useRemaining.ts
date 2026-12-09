import { useEffect, useState } from 'react'

/** Milliseconds left until a server-time deadline, updated every frame. */
export function useRemaining(deadline: number | undefined, offset: number): number {
  const compute = () => (deadline ? Math.max(0, deadline - (Date.now() + offset)) : 0)
  const [ms, setMs] = useState(compute)
  useEffect(() => {
    if (!deadline) return
    let raf = 0
    const tick = () => {
      setMs(Math.max(0, deadline - (Date.now() + offset)))
      raf = requestAnimationFrame(tick)
    }
    tick()
    return () => cancelAnimationFrame(raf)
  }, [deadline, offset])
  return ms
}
