import { useCallback, useEffect, useRef, useState } from 'react'
import { useOutletContext, useSearchParams } from 'react-router-dom'
import { adminApi } from './adminApi'
import { DIFFICULTY_LABEL, type AdminMeta, type AdminQuestion, type QuestionList } from './types'
import { QuestionEditor, type QuestionPatch } from './QuestionEditor'
import { SourceBadge } from './SourceBadge'
import { Button } from '../ui/Button'

/** Review drafts one at a time. Keys: A approve · R reject · E edit · U undo · ←/→ browse. */
export function ReviewPage() {
  const { meta } = useOutletContext<{ meta: AdminMeta }>()
  const [params] = useSearchParams()
  const batch = params.get('batch')
  const [queue, setQueue] = useState<AdminQuestion[]>([])
  const [i, setI] = useState(0)
  const [loaded, setLoaded] = useState(false)
  const [editing, setEditing] = useState(false)
  const [error, setError] = useState('')
  const [lastAction, setLastAction] = useState<AdminQuestion | null>(null)
  const [approvedCount, setApprovedCount] = useState(0)
  const busy = useRef(false)

  useEffect(() => {
    setLoaded(false)
    adminApi<QuestionList>(`/questions?status=draft&sort=oldest${batch ? `&batch_id=${batch}` : ''}`)
      .then((r) => { setQueue(r.questions); setI(0); setLoaded(true) })
      .catch((e) => setError((e as Error).message))
  }, [batch])

  const q = queue[Math.min(i, queue.length - 1)]

  const decide = useCallback(async (kind: 'approve' | 'reject') => {
    if (!q || busy.current) return
    busy.current = true; setError('')
    try {
      await adminApi(`/questions/${q.id}/${kind}`, {})
      setLastAction(q)
      if (kind === 'approve') setApprovedCount((n) => n + 1)
      setQueue((qs) => qs.filter((x) => x.id !== q.id))
      setEditing(false)
    } catch (e) { setError((e as Error).message) } finally { busy.current = false }
  }, [q])

  const undo = useCallback(async () => {
    if (!lastAction || busy.current) return
    busy.current = true
    try {
      const restored = await adminApi<AdminQuestion>(`/questions/${lastAction.id}/reset`, {})
      setQueue((qs) => [restored, ...qs]); setI(0); setLastAction(null)
    } catch (e) { setError((e as Error).message) } finally { busy.current = false }
  }, [lastAction])

  const save = async (patch: QuestionPatch) => {
    if (!q) return
    try {
      const updated = await adminApi<AdminQuestion>(`/questions/${q.id}`, patch, 'PATCH')
      setQueue((qs) => qs.map((x) => (x.id === q.id ? updated : x)))
      setEditing(false); setError('')
    } catch (e) { setError((e as Error).message) }
  }

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const t = e.target as HTMLElement
      if (editing || e.metaKey || e.ctrlKey || e.altKey || ['INPUT', 'TEXTAREA', 'SELECT'].includes(t.tagName)) return
      const k = e.key.toLowerCase()
      if (k === 'a') void decide('approve')
      else if (k === 'r') void decide('reject')
      else if (k === 'e') { e.preventDefault(); setEditing(true) }
      else if (k === 'u') void undo()
      else if (k === 'arrowright') setI((n) => Math.min(n + 1, queue.length - 1))
      else if (k === 'arrowleft') setI((n) => Math.max(n - 1, 0))
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [decide, undo, editing, queue.length])

  if (!loaded) return <p className="dim">Loading…</p>
  if (!q) return (
    <div className="card stack" style={{ textAlign: 'center' }}>
      <h2>All caught up</h2>
      <p className="dim">{approvedCount ? `You approved ${approvedCount} this session.` : 'No draft questions waiting.'} Generate another batch whenever you like.</p>
      {lastAction && <Button variant="alt" onClick={undo}>Undo last (U)</Button>}
    </div>
  )

  return (
    <div className="stack">
      <div className="hud"><span>{queue.length} draft{queue.length === 1 ? '' : 's'} left{batch ? ` · batch #${batch}` : ''}</span><span>{Math.min(i, queue.length - 1) + 1} / {queue.length}</span></div>
      <div className="card stack review-card">
        <div className="wrap">
          {q.topics.map((t) => <span key={t} className="chip">{meta.topics.find((x) => x.slug === t)?.name ?? t}</span>)}
          <span className="chip">{DIFFICULTY_LABEL[q.difficulty]}</span>
          <span className="chip">{q.generated_by === 'ai' ? 'AI-generated' : q.generated_by}</span>
        </div>
        {editing ? (
          <QuestionEditor question={q} topics={meta.topics} onSave={save} onCancel={() => setEditing(false)} error={error} />
        ) : (
          <>
            <h2 className="rq">{q.prompt}</h2>
            <ul className="opts">
              <li className="right">✓ {q.correct_answer}</li>
              {q.wrong_answers.map((w) => <li key={w}>{w}</li>)}
            </ul>
            {q.explanation && <p className="dim">{q.explanation}</p>}
            <p><span className="dim">Source: </span><SourceBadge q={q} /></p>
          </>
        )}
      </div>
      {!editing && (
        <>
          <p className="err" role="alert">{error}</p>
          <div className="wrap actions">
            <Button onClick={() => decide('approve')}>Approve (A)</Button>
            <Button variant="hot" onClick={() => decide('reject')}>Reject (R)</Button>
            <Button variant="alt" onClick={() => setEditing(true)}>Edit (E)</Button>
            <Button variant="alt" disabled={!lastAction} onClick={undo}>Undo (U)</Button>
          </div>
          <p className="dim">← → to browse without deciding.</p>
        </>
      )}
    </div>
  )
}
