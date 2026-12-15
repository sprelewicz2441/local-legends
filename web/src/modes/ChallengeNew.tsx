import { useState } from 'react'
import { Link, Navigate, useNavigate } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import type { Challenge } from '../lib/types'
import { visitorInfo } from '../lib/visitor'
import { Button } from '../ui/Button'
import { CategoryIcon } from '../ui/CategoryIcon'
import { Chip } from '../ui/Chip'

const DIFFICULTIES = ['mixed', 'easy', 'medium', 'hard']
const ROUNDS = [{ n: 1, label: 'Single round' }, { n: 3, label: 'Best of 3' }, { n: 5, label: 'Best of 5' }]
const QUESTIONS = [3, 5, 7, 10, 15]

export function ChallengeNew() {
  const city = useCity()
  const nav = useNavigate()
  const { user } = useAuth()
  const [rounds, setRounds] = useState(3)
  const [perRound, setPerRound] = useState(5)
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [email, setEmail] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  if (user === undefined) return <div className="screen center"><p className="dim">Loading…</p></div>
  if (!user) return <Navigate to={`/${city.slug}/signin?next=${encodeURIComponent(`/${city.slug}/challenge/new`)}`} replace />

  const toggle = (slug: string) => setTopics((t) => (t.includes(slug) ? t.filter((x) => x !== slug) : [...t, slug]))
  const create = async () => {
    setBusy(true); setError('')
    try {
      const c = await api<Challenge>(`/cities/${city.slug}/challenges`, {
        rounds_total: rounds, questions_per_round: perRound, topic_slugs: topics, difficulty, invite_email: email.trim() || undefined, visitor: visitorInfo(),
      })
      nav(`/${city.slug}/c/${c.token}`)
    } catch (e) { setError(e instanceof ApiError ? e.message : 'Could not create the challenge.') } finally { setBusy(false) }
  }

  return (
    <div className="screen">
      <div className="logo" style={{ marginTop: 8 }}>New<br /><span>challenge</span></div>
      <div className="card stack">
        <div className="hud">Rounds</div>
        <div className="wrap">{ROUNDS.map((r) => <Chip key={r.n} on={rounds === r.n} onClick={() => setRounds(r.n)}>{r.label}</Chip>)}</div>
        <div className="hud">Questions per round</div>
        <div className="wrap">{QUESTIONS.map((n) => <Chip key={n} on={perRound === n} onClick={() => setPerRound(n)}>{n}</Chip>)}</div>
        <div className="hud">Topics (none = all)</div>
        <div className="wrap">
          {city.topics.map((t) => <Chip key={t.slug} on={topics.includes(t.slug)} onClick={() => toggle(t.slug)}><CategoryIcon name={t.icon} size={16} />{t.name}</Chip>)}
        </div>
        <div className="hud">Difficulty</div>
        <div className="wrap">{DIFFICULTIES.map((d) => <Chip key={d} on={difficulty === d} onClick={() => setDifficulty(d)}>{d}</Chip>)}</div>
        <div className="hud">Email the invite (optional)</div>
        <input className="input" type="email" aria-label="Friend's email" placeholder="friend@example.com" value={email} onChange={(e) => setEmail(e.target.value)} />
        <p className="dim">You'll also get a link to send by text or any app. Each player has 24 hours per round.</p>
      </div>
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      <Button onClick={create} disabled={busy}>Create challenge</Button>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}/challenge`}>Back</Link>
    </div>
  )
}
