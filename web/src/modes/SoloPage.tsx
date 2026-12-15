import { useEffect, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import { loadBest, saveRun } from '../lib/runs'
import type { MyGames, RunView } from '../lib/types'
import { visitorInfo } from '../lib/visitor'
import { Button } from '../ui/Button'
import { CategoryIcon } from '../ui/CategoryIcon'
import { Chip } from '../ui/Chip'
import { AccountBar } from './AccountBar'

const DIFFICULTIES = ['mixed', 'easy', 'medium', 'hard']

/** Solo: pick topics, play, try to beat your best. No account needed; signing in keeps your history. */
export function SoloPage() {
  const city = useCity()
  const nav = useNavigate()
  const { user } = useAuth()
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [count, setCount] = useState(10)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [serverBest, setServerBest] = useState<MyGames['solo']['best']>(null)
  const local = loadBest(city.slug)
  const best = serverBest && (!local || serverBest.score > local.score) ? serverBest : local

  useEffect(() => {
    if (!user) return
    api<MyGames>('/me/games').then((g) => setServerBest(g.solo.best)).catch(() => undefined)
  }, [user])

  const toggle = (slug: string) => setTopics((t) => (t.includes(slug) ? t.filter((x) => x !== slug) : [...t, slug]))
  const start = async () => {
    setBusy(true); setError('')
    try {
      const run = await api<RunView>(`/cities/${city.slug}/solo`, { settings: { topic_slugs: topics, difficulty, count }, visitor: visitorInfo() })
      saveRun({ id: run.id, token: run.token, back: `/${city.slug}/solo` })
      nav(`/${city.slug}/run/${run.id}`)
    } catch (e) { setError(e instanceof ApiError ? e.message : 'Could not start. Try again.') } finally { setBusy(false) }
  }

  return (
    <div className="screen">
      <AccountBar />
      <div className="logo" style={{ marginTop: 8 }}>Solo<br /><span>{city.name}</span></div>
      {best && <p className="dim" style={{ textAlign: 'center' }}>Your best: <b>{best.score}</b> ({best.correct}/{best.total} right)</p>}
      <div className="card stack">
        <div className="hud">Topics (none = all)</div>
        <div className="wrap">
          {city.topics.map((t) => <Chip key={t.slug} on={topics.includes(t.slug)} onClick={() => toggle(t.slug)}><CategoryIcon name={t.icon} size={16} />{t.name}</Chip>)}
        </div>
        <div className="hud">Difficulty</div>
        <div className="wrap">{DIFFICULTIES.map((d) => <Chip key={d} on={difficulty === d} onClick={() => setDifficulty(d)}>{d}</Chip>)}</div>
        <div className="hud">Questions</div>
        <div className="wrap">{[5, 10, 15, 20].map((n) => <Chip key={n} on={count === n} onClick={() => setCount(n)}>{n}</Chip>)}</div>
      </div>
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      <Button onClick={start} disabled={busy}>Start</Button>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
    </div>
  )
}
