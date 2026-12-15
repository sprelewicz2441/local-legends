import { visitorInfo } from '../lib/visitor'
import { useState, type FormEvent } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { api } from '../lib/api'
import { saveSession } from '../lib/session'
import type { RoomSession } from '../lib/types'
import { useCity } from '../lib/city'
import { Button } from '../ui/Button'
import { Chip } from '../ui/Chip'
import { CategoryIcon } from '../ui/CategoryIcon'

const DIFFICULTIES = ['mixed', 'easy', 'medium', 'hard']

/** Landing page and also the join page when a room code is in the URL. */
export function HomePage() {
  const city = useCity()
  const { code: urlCode } = useParams()
  const nav = useNavigate()
  const [mode, setMode] = useState<'join' | 'host'>('join')
  const [code, setCode] = useState(urlCode?.toUpperCase() ?? '')
  const [name, setName] = useState('')
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [count, setCount] = useState(10)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const go = async (fn: () => Promise<RoomSession>) => {
    setBusy(true); setError('')
    try {
      const s = await fn()
      saveSession(s)
      nav(`/${city.slug}/play/${s.code}`)
    } catch (e) {
      setError((e as Error).message)
    } finally { setBusy(false) }
  }

  const submit = (e: FormEvent) => {
    e.preventDefault()
    if (mode === 'join') {
      void go(() => api<RoomSession>(`/cities/${city.slug}/rooms/${code.trim().toUpperCase()}/players`, { name, visitor: visitorInfo() }))
    } else {
      void go(() => api<RoomSession>(`/cities/${city.slug}/rooms`, { name, settings: { topics, difficulty, count }, visitor: visitorInfo() }))
    }
  }
  const toggle = (slug: string) => setTopics((t) => (t.includes(slug) ? t.filter((x) => x !== slug) : [...t, slug]))

  return (
    <form className="screen" onSubmit={submit}>
      <div className="logo" style={{ marginTop: 24 }}>Local<br /><span>Legends</span></div>
      <div className="hud" style={{ justifyContent: 'center' }}>{city.name}</div>
      <div className="grow" />
      {mode === 'join' && (
        <input className="input code" aria-label="Room code" placeholder="ROOM CODE" maxLength={4} autoCapitalize="characters"
          autoComplete="off" value={code} onChange={(e) => setCode(e.target.value.toUpperCase())} />
      )}
      <input className="input" aria-label="Display name" placeholder="Display name" maxLength={16} autoComplete="nickname"
        value={name} onChange={(e) => setName(e.target.value)} />
      {mode === 'host' && (
        <div className="card stack">
          <div className="hud">Topics (none = all)</div>
          <div className="wrap">
            {city.topics.map((t) => (
              <Chip key={t.slug} on={topics.includes(t.slug)} onClick={() => toggle(t.slug)}><CategoryIcon name={t.icon} size={16} />{t.name}</Chip>
            ))}
          </div>
          <div className="hud">Difficulty</div>
          <div className="wrap">{DIFFICULTIES.map((d) => <Chip key={d} on={difficulty === d} onClick={() => setDifficulty(d)}>{d}</Chip>)}</div>
          <div className="hud">Questions</div>
          <div className="wrap">{[5, 10, 15, 20].map((n) => <Chip key={n} on={count === n} onClick={() => setCount(n)}>{n}</Chip>)}</div>
        </div>
      )}
      <p className="err" role="alert">{error}</p>
      <Button type="submit" disabled={busy || !name.trim() || (mode === 'join' && code.length < 4)}>
        {mode === 'join' ? 'Join game' : 'Create room'}
      </Button>
      <Button type="button" variant="alt" onClick={() => { setMode(mode === 'join' ? 'host' : 'join'); setError('') }}>
        {mode === 'join' ? 'Host a game' : 'I have a room code'}
      </Button>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Other ways to play</Link>
    </form>
  )
}
