import type { LeaderEntry } from '../lib/types'

export function Leaderboard({ entries, meId, limit, marks }: {
  entries: LeaderEntry[]
  meId?: string
  limit?: number
  /** Optional per-player correctness marks for the reveal screen. */
  marks?: Record<string, boolean | undefined>
}) {
  const rows = limit ? entries.slice(0, limit) : entries
  return (
    <ol className="lb-list">
      {rows.map((e) => (
        <li key={e.id} className={`lb${e.id === meId ? ' me' : ''}`}>
          <span className="n">{e.rank}</span>
          <span className="name">{e.name}</span>
          {marks && marks[e.id] !== undefined && <span className={marks[e.id] ? 'ok' : 'no'} aria-label={marks[e.id] ? 'correct' : 'wrong'}>{marks[e.id] ? '✓' : '✗'}</span>}
          {e.moved ? <span className={`moved ${e.moved > 0 ? 'up' : 'down'}`} aria-label={`${e.moved > 0 ? 'up' : 'down'} ${Math.abs(e.moved)}`}>{e.moved > 0 ? '▲' : '▼'}{Math.abs(e.moved)}</span> : null}
          {e.delta ? <span className="delta">+{e.delta}</span> : null}
          <span className="s">{e.score}</span>
        </li>
      ))}
    </ol>
  )
}
