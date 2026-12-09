import type { LeaderEntry } from '../lib/types'

/** Top three. Rises in order 3 → 2 → 1 (animation off under reduce-motion). */
export function Podium({ entries }: { entries: LeaderEntry[] }) {
  const slot = (rank: number) => entries.find((e) => e.rank === rank)
  return (
    <div className="podium">
      {[2, 1, 3].map((r) => {
        const e = slot(r)
        return e ? (
          <div key={r} className={`step r${r}`}>
            <span className="place">{r}</span><span className="who">{e.name}</span><span className="pts">{e.score}</span>
          </div>
        ) : null
      })}
    </div>
  )
}
