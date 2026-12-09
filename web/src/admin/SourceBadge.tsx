import type { AdminQuestion } from './types'

/** Source link with a trust signal: was this exact page among the search results Claude retrieved? */
export function SourceBadge({ q }: { q: Pick<AdminQuestion, 'source_url' | 'source_verified' | 'generated_by'> }) {
  if (!q.source_url) return <span className="badge warn">No source link</span>
  let host = q.source_url
  try { host = new URL(q.source_url).hostname.replace(/^www\./, '') } catch { /* keep raw */ }
  return (
    <span className="source">
      <a href={q.source_url} target="_blank" rel="noreferrer noopener">{host} ↗</a>
      {q.generated_by === 'ai' && (q.source_verified
        ? <span className="badge ok" title="This page was in the web search results Claude retrieved">✓ found in search</span>
        : <span className="badge warn" title="Claude gave this link but it was not among the pages it retrieved. Check it by hand.">⚠ not seen in search</span>)}
    </span>
  )
}
