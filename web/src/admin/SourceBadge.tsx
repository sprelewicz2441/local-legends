import type { AdminQuestion } from './types'

/** Source link with a trust signal: was this exact page among the search results Claude retrieved? */
export function SourceBadge({ q }: { q: Pick<AdminQuestion, 'source_url' | 'source_verified' | 'generated_by'> }) {
  if (!q.source_url) return <span className="badge warn">No source link</span>
  let host = q.source_url
  try { host = new URL(q.source_url).hostname.replace(/^www\./, '') } catch { /* keep raw */ }
  return (
    <span className="source">
      <a href={q.source_url} target="_blank" rel="noreferrer noopener">{host} ↗</a>
      {(q.generated_by === 'ai' || q.generated_by === 'claude_code') && (q.source_verified
        ? <span className="badge ok" title="This page appeared in the web search that backed this question. Skim it to confirm.">✓ found in search</span>
        : <span className="badge warn" title="This link was not confirmed against a retrieved page. Check it by hand.">⚠ not checked</span>)}
    </span>
  )
}
