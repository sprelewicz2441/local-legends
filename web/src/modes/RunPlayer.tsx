import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react'
import { api, ApiError } from '../lib/api'
import type { RunView } from '../lib/types'
import { useRemaining } from '../lib/useRemaining'
import { Button } from '../ui/Button'
import { CategoryIcon } from '../ui/CategoryIcon'
import { CountdownRing } from '../ui/CountdownRing'
import { ScorePop } from '../ui/ScorePop'

const LETTERS = ['A', 'B', 'C', 'D']
const GRACE_MS = 2200 // server allows 2s past the deadline; ask again after that so a missed question closes itself

/** Plays one run (a Solo game, or one turn of a Challenge round). The server holds the clock; this only draws it. */
export function RunPlayer({ runId, token, initial, onFinished }: { runId: number; token: string; initial?: RunView; onFinished: (run: RunView) => ReactNode }) {
  const [run, setRun] = useState<RunView | null>(initial ?? null)
  const [offset, setOffset] = useState(() => (initial ? initial.server_now - Date.now() : 0))
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const headers = { 'X-Run-Token': token }

  const accept = useCallback((r: RunView) => { setRun(r); setOffset(r.server_now - Date.now()); setError('') }, [])
  const fail = (e: unknown) => setError(e instanceof ApiError ? e.message : 'Something went wrong. Try again.')

  useEffect(() => {
    if (initial) return
    api<RunView>(`/runs/${runId}`, undefined, 'GET', headers).then(accept).catch(fail)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [runId])

  const answer = async (choice: string) => {
    setBusy(true)
    try { accept(await api<RunView>(`/runs/${runId}/answer`, { choice }, 'POST', headers)) } catch (e) { fail(e) } finally { setBusy(false) }
  }
  const next = async () => {
    setBusy(true)
    try { accept(await api<RunView>(`/runs/${runId}/next`, {}, 'POST', headers)) } catch (e) { fail(e) } finally { setBusy(false) }
  }
  const resync = useCallback(() => { api<RunView>(`/runs/${runId}`, undefined, 'GET', headers).then(accept).catch(fail) }, [runId]) // eslint-disable-line react-hooks/exhaustive-deps

  if (!run) return <div className="screen center">{error ? <p className="err" role="alert">{error}</p> : <p className="dim">Loading…</p>}</div>
  if (run.phase === 'finished') return <>{onFinished(run)}</>
  return run.phase === 'question'
    ? <QuestionView key={run.index} run={run} offset={offset} busy={busy} error={error} onAnswer={answer} onResync={resync} />
    : <RevealView run={run} busy={busy} error={error} onNext={next} />
}

function QuestionView({ run, offset, busy, error, onAnswer, onResync }: { run: RunView; offset: number; busy: boolean; error: string; onAnswer: (c: string) => void; onResync: () => void }) {
  const [picked, setPicked] = useState<string | null>(null)
  const remaining = useRemaining(run.deadline_at, offset)
  const asked = useRef(false)
  const open = !picked && remaining > 0 && !busy

  // Out of time with no answer: after the server's grace period, ask it to close the question.
  useEffect(() => {
    if (picked || remaining > 0 || asked.current) return
    asked.current = true
    const t = setTimeout(onResync, GRACE_MS)
    return () => clearTimeout(t)
  }, [picked, remaining, onResync])

  const icon = run.topics?.[0]?.icon ?? 'pin'
  return (
    <div className="screen">
      <div className="hud"><span><CategoryIcon name={icon} size={16} /> Q {run.index + 1}/{run.total}</span><span>{run.score} pts</span></div>
      <CountdownRing remainingMs={remaining} totalMs={run.question_ms} />
      <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{run.prompt}</h1>
      <div className="answers">
        {run.options?.map((o, i) => (
          <button key={o} className={`ans${picked === o ? ' lock' : ''}`} disabled={!open} onClick={() => { setPicked(o); onAnswer(o) }}>
            <i>{LETTERS[i]}</i>{o}
          </button>
        ))}
      </div>
      <p className="err" role="alert">{error}</p>
      <p className="dim" style={{ textAlign: 'center' }} aria-live="polite">{picked ? 'Locked in' : remaining === 0 ? 'Time’s up' : ' '}</p>
    </div>
  )
}

function RevealView({ run, busy, error, onNext }: { run: RunView; busy: boolean; error: string; onNext: () => void }) {
  const r = run.result
  return (
    <div className="screen">
      <div className="hud"><span>Q {run.index + 1}/{run.total}</span><span>{run.score} pts</span></div>
      <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{run.prompt}</h1>
      <div className="answers">
        {run.options?.map((o) => {
          const cls = o === run.correct ? 'right' : o === r?.choice ? 'wrong' : 'dim'
          return <div key={o} className={`ans ${cls}`} style={{ cursor: 'default' }}>{o}{o === r?.choice && <span style={{ marginLeft: 'auto' }}>YOU</span>}</div>
        })}
      </div>
      {r?.correct ? <ScorePop base={r.base} bonus={r.bonus} /> : <div className="pop miss">{r?.choice ? 'Not quite' : 'No answer'}</div>}
      {(run.explanation || run.source_url) && (
        <div className="card blurb">
          {run.explanation && <p>{run.explanation}</p>}
          {run.source_url && <a href={run.source_url} target="_blank" rel="noopener noreferrer">Read the source ↗</a>}
        </div>
      )}
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      <Button onClick={onNext} disabled={busy}>{run.last ? 'See results' : 'Next question'}</Button>
    </div>
  )
}

/** Per-question recap shown at the end of a run. */
export function RunRecap({ run }: { run: RunView }) {
  const s = run.summary
  if (!s) return null
  return (
    <div className="card stack">
      <div className="hud"><span>Your answers</span><span>{s.correct_count}/{s.total} right</span></div>
      <ol className="recap">
        {s.answers.map((a, i) => (
          <li key={i} className={a.correct ? 'ok' : 'miss'}>
            <span className="rq2">{a.prompt}</span>
            <span className="dim">{a.correct ? `✓ ${a.correct_answer}` : `✗ ${a.choice ?? 'no answer'} · answer: ${a.correct_answer}`}</span>
          </li>
        ))}
      </ol>
    </div>
  )
}
