import { useCallback, useEffect, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { adminApi } from './adminApi'
import { DIFFICULTY_LABEL, type AdminMeta, type AdminQuestion, type QuestionList } from './types'
import { QuestionEditor, type QuestionPatch } from './QuestionEditor'
import { SourceBadge } from './SourceBadge'
import { Button } from '../ui/Button'

const FLAG_TEXT: Record<string, string> = {
  too_hard: 'Very few get it right', too_easy: 'Almost everyone gets it right',
  easier_than_labelled: 'Easier than its Hard label', harder_than_labelled: 'Harder than its Easy label',
}

/** Every question with live stats, to spot bad ones. */
export function LibraryPage() {
  const { meta } = useOutletContext<{ meta: AdminMeta }>()
  const [f, setF] = useState({ status: 'approved', topic: '', q: '', sort: 'pct_asc', flagged: false, page: 1 })
  const [data, setData] = useState<QuestionList | null>(null)
  const [open, setOpen] = useState<number | null>(null)
  const [editing, setEditing] = useState<number | null>(null)
  const [error, setError] = useState('')

  const load = useCallback(() => {
    const p = new URLSearchParams({ sort: f.sort, page: String(f.page) })
    if (f.status) p.set('status', f.status)
    if (f.topic) p.set('topic', f.topic)
    if (f.q) p.set('q', f.q)
    if (f.flagged) p.set('flagged', '1')
    adminApi<QuestionList>(`/questions?${p}`).then(setData).catch((e) => setError((e as Error).message))
  }, [f])
  useEffect(() => { const t = setTimeout(load, f.q ? 250 : 0); return () => clearTimeout(t) }, [load, f.q])

  const act = async (q: AdminQuestion, kind: 'approve' | 'reject' | 'reset') => {
    try { await adminApi(`/questions/${q.id}/${kind}`, {}); load() } catch (e) { setError((e as Error).message) }
  }
  const save = async (q: AdminQuestion, patch: QuestionPatch) => {
    try { await adminApi(`/questions/${q.id}`, patch, 'PATCH'); setEditing(null); setError(''); load() } catch (e) { setError((e as Error).message) }
  }
  const set = (patch: Partial<typeof f>) => setF((x) => ({ ...x, page: 1, ...patch }))

  return (
    <div className="stack">
      <div className="card wrap filters">
        <select className="input" aria-label="Status" value={f.status} onChange={(e) => set({ status: e.target.value })}>
          <option value="">All statuses</option>{['draft', 'approved', 'rejected'].map((s) => <option key={s} value={s}>{s} ({data?.counts[s] ?? 0})</option>)}
        </select>
        <select className="input" aria-label="Topic" value={f.topic} onChange={(e) => set({ topic: e.target.value })}>
          <option value="">All topics</option>{meta.topics.map((t) => <option key={t.slug} value={t.slug}>{t.name}</option>)}
        </select>
        <select className="input" aria-label="Sort" value={f.sort} onChange={(e) => set({ sort: e.target.value })}>
          <option value="pct_asc">Hardest first (% correct ↑)</option><option value="pct_desc">Easiest first</option>
          <option value="served">Most served</option><option value="newest">Newest</option><option value="oldest">Oldest</option>
        </select>
        <input className="input" aria-label="Search" placeholder="Search text…" value={f.q} onChange={(e) => set({ q: e.target.value })} />
        <label className="chip"><input type="checkbox" checked={f.flagged} onChange={(e) => set({ flagged: e.target.checked })} /> Flagged only</label>
      </div>
      <p className="err" role="alert">{error}</p>
      {data && <div className="hud"><span>{data.total} questions</span><span>{data.page > 1 && <button className="link" onClick={() => setF({ ...f, page: f.page - 1 })}>← Prev</button>} Page {data.page} {data.page * data.per_page < data.total && <button className="link" onClick={() => setF({ ...f, page: f.page + 1 })}>Next →</button>}</span></div>}
      <div className="table" role="table">
        {data?.questions.map((q) => (
          <div key={q.id} className={`row${q.flags.length ? ' flagged' : ''}`} role="row">
            <button className="rowmain" onClick={() => setOpen(open === q.id ? null : q.id)} aria-expanded={open === q.id}>
              <span className="p">{q.prompt}</span>
              <span className="m">{q.status} · {DIFFICULTY_LABEL[q.difficulty]} · {q.topics.join(', ')}</span>
              <span className="s">{q.times_served ? `${q.percent_correct}% of ${q.times_served}` : 'not served'}{q.avg_answer_ms ? ` · ${(q.avg_answer_ms / 1000).toFixed(1)}s` : ''}</span>
            </button>
            {q.flags.length > 0 && <div className="flags">{q.flags.map((fl) => <span key={fl} className="badge warn">{FLAG_TEXT[fl]}</span>)}</div>}
            {open === q.id && (
              <div className="stack detail">
                {editing === q.id ? <QuestionEditor question={q} topics={meta.topics} onSave={(p) => save(q, p)} onCancel={() => setEditing(null)} error={error} /> : (
                  <>
                    <ul className="opts"><li className="right">✓ {q.correct_answer}</li>{q.wrong_answers.map((w) => <li key={w}>{w}</li>)}</ul>
                    {q.explanation && <p className="dim">{q.explanation}</p>}
                    <p><span className="dim">Source: </span><SourceBadge q={q} /></p>
                    <div className="wrap">
                      {q.status !== 'approved' && <Button onClick={() => act(q, 'approve')}>Approve</Button>}
                      {q.status !== 'rejected' && <Button variant="hot" onClick={() => act(q, 'reject')}>Reject</Button>}
                      {q.status !== 'draft' && <Button variant="alt" onClick={() => act(q, 'reset')}>Back to draft</Button>}
                      <Button variant="alt" onClick={() => setEditing(q.id)}>Edit</Button>
                    </div>
                  </>
                )}
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  )
}
