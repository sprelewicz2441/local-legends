import { useCallback, useEffect, useState } from 'react'
import { Link, useOutletContext } from 'react-router-dom'
import { adminApi } from './adminApi'
import type { AdminMeta, Batch } from './types'
import { Button } from '../ui/Button'
import { Chip } from '../ui/Chip'

export function GeneratePage() {
  const { meta } = useOutletContext<{ meta: AdminMeta }>()
  const [city, setCity] = useState(meta.cities[0]?.slug ?? '')
  const [topics, setTopics] = useState<string[]>([])
  const [count, setCount] = useState(20)
  const [difficulty, setDifficulty] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [batches, setBatches] = useState<Batch[]>([])

  const load = useCallback(() => adminApi<{ batches: Batch[] }>('/batches').then((r) => setBatches(r.batches)).catch(() => {}), [])
  useEffect(() => { void load() }, [load])
  const anyRunning = batches.some((b) => b.status === 'running')
  useEffect(() => {
    if (!anyRunning) return
    const t = setInterval(load, 4000)
    return () => clearInterval(t)
  }, [anyRunning, load])

  const start = async () => {
    setBusy(true); setError('')
    try {
      await adminApi('/batches', { city_slug: city, topic_slugs: topics, count, difficulty })
      await load()
    } catch (e) { setError((e as Error).message) } finally { setBusy(false) }
  }
  const toggle = (s: string) => setTopics((t) => (t.includes(s) ? t.filter((x) => x !== s) : [...t, s]))

  return (
    <div className="stack">
      <div className="card stack">
        <h2>Generate questions</h2>
        <p className="dim">Claude searches the web, writes the questions and attaches a source link to each. Everything lands as a <b>draft</b>; nothing goes live until you approve it. Model: {meta.model}.</p>
        {!meta.generation_enabled && <p className="dim">Automatic generation is off (no ANTHROPIC_API_KEY on the server). Drafts written in Claude Code and loaded with <code>bin/rails questions:import</code> show up under Recent batches and in Review.</p>}
        <label className="stack">City
          <select className="input" value={city} onChange={(e) => setCity(e.target.value)}>{meta.cities.map((c) => <option key={c.slug} value={c.slug}>{c.name}</option>)}</select>
        </label>
        <div className="hud">Topics (none = all)</div>
        <div className="wrap">{meta.topics.map((t) => <Chip key={t.slug} on={topics.includes(t.slug)} onClick={() => toggle(t.slug)}>{t.name}</Chip>)}</div>
        <div className="hud">How many</div>
        <div className="wrap">{[10, 20, 30, 40].map((n) => <Chip key={n} on={count === n} onClick={() => setCount(n)}>{n}</Chip>)}</div>
        <div className="hud">Difficulty</div>
        <div className="wrap">{[['', 'Mixed'], ['1', 'Easy'], ['2', 'Medium'], ['3', 'Hard']].map(([v, l]) => <Chip key={v} on={difficulty === v} onClick={() => setDifficulty(v)}>{l}</Chip>)}</div>
        <p className="err" role="alert">{error}</p>
        <Button onClick={start} disabled={busy || !meta.generation_enabled || !city}>{busy ? 'Starting…' : `Generate ${count} questions`}</Button>
      </div>

      <h2>Recent batches</h2>
      {batches.length === 0 && <p className="dim">No batches yet.</p>}
      {batches.map((b) => (
        <div key={b.id} className="card batch">
          <div><b>#{b.id}</b> · {b.city_slug} · {b.topic_slugs.join(', ')} · {b.requested_count} requested
            <span className={`badge ${b.status === 'done' ? 'ok' : b.status === 'failed' ? 'warn' : ''}`}>{b.status === 'running' ? 'running… (1–3 min)' : b.status}</span></div>
          {b.status === 'done' && <div className="dim">{b.created_count} drafts created, {b.skipped_count} skipped (duplicates or malformed){b.notes ? ` · ${b.notes}` : ''}</div>}
          {b.status === 'failed' && <div className="err" style={{ textAlign: 'left' }}>{b.error}</div>}
          {b.status === 'done' && b.draft_count > 0 && <Link to={`/admin/review?batch=${b.id}`}>Review {b.draft_count} draft{b.draft_count === 1 ? '' : 's'} →</Link>}
        </div>
      ))}
    </div>
  )
}
