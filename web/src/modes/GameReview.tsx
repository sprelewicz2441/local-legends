import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { api } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import type { HistoryRow, RunView } from '../lib/types'
import { AccountBar } from './AccountBar'
import { RunRecap } from './RunPlayer'

/** One finished game, question by question: what you picked and what was right. */
export function GameReview() {
  const { id = '' } = useParams()
  const city = useCity()
  const { user } = useAuth()
  const [data, setData] = useState<(HistoryRow & { summary: RunView['summary'] }) | null>(null)
  const [error, setError] = useState('')
  useEffect(() => {
    if (!user) return
    api<HistoryRow & { summary: RunView['summary'] }>(`/me/runs/${id}`).then(setData).catch((e) => setError((e as Error).message))
  }, [id, user])
  const back = `/${city.slug}/challenge`
  return (
    <div className="screen console">
      <AccountBar />
      <header className="c-head"><span className="c-eyebrow">{data ? `${data.detail} · ${new Date(data.finished_at).toLocaleDateString()}` : 'Game'}</span><h1 className="c-title">{data?.mode ?? 'Your answers'}</h1></header>
      {data && <div className="intro-title">{data.score}</div>}
      <p className="err" role="alert">{error}</p>
      {data && <RunRecap run={{ summary: data.summary } as RunView} />}
      {!data && !error && <p className="dim" style={{ textAlign: 'center' }}>Loading…</p>}
      <div className="grow" />
      <footer className="c-prompts"><Link className="c-prompt back" to={back}><span className="c-glyph" aria-hidden>B</span>Back</Link><span /></footer>
    </div>
  )
}
