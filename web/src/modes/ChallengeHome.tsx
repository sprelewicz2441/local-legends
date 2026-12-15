import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { api } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import type { ChallengeSummary, MyGames } from '../lib/types'
import { AccountBar } from './AccountBar'

function line(c: ChallengeSummary): string {
  const other = c.you === 'creator' ? c.opponent?.name : c.creator.name
  if (c.status === 'open') return 'Waiting for a friend to accept'
  if (c.status === 'cancelled' || c.status === 'expired') return c.status
  const score = `${c.your_wins ?? 0}–${c.their_wins ?? 0}`
  if (c.status === 'finished') {
    if (!c.winner) return `Level ${score}`
    const youWon = c.winner.id === (c.you === 'creator' ? c.creator.id : c.opponent?.id)
    return `${youWon ? 'You won' : `${c.winner.name} won`} ${score}`
  }
  return c.my_turn ? `Your turn · ${score}` : `Waiting for ${other} · ${score}`
}

/** "My games": matches (your turn first) with a button to start a new one. */
export function ChallengeHome() {
  const city = useCity()
  const { user } = useAuth()
  const [games, setGames] = useState<MyGames | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!user) return
    api<MyGames>('/me/games').then(setGames).catch((e) => setError((e as Error).message))
  }, [user])

  if (user === undefined) return <div className="screen center"><p className="dim">Loading…</p></div>
  if (!user) {
    return (
      <div className="screen">
        <AccountBar />
        <div className="logo" style={{ marginTop: 8 }}>Challenge<br /><span>a friend</span></div>
        <p className="dim" style={{ textAlign: 'center' }}>Play head-to-head, a few rounds, whenever you each have a minute. Sign in so the game can find you again.</p>
        <div className="grow" />
        <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/signin?next=${encodeURIComponent(`/${city.slug}/challenge`)}`}>Sign in with email</Link>
        <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
      </div>
    )
  }
  const mine = (games?.challenges ?? []).filter((c) => c.status === 'open' || c.status === 'active')
  const past = (games?.challenges ?? []).filter((c) => !(c.status === 'open' || c.status === 'active'))
  const Row = ({ c }: { c: ChallengeSummary }) => (
    <Link to={`/${city.slug}/c/${c.token}`} className={`row-link card${c.my_turn ? ' turn' : ''}`}>
      <b>vs {c.you === 'creator' ? c.opponent?.name ?? 'a friend' : c.creator.name}</b>
      <span className="dim">{line(c)}</span>
    </Link>
  )
  return (
    <div className="screen">
      <AccountBar />
      <div className="logo" style={{ marginTop: 8 }}>My<br /><span>games</span></div>
      <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/challenge/new`}>New challenge</Link>
      <p className="err" role="alert">{error}</p>
      {games && mine.length === 0 && past.length === 0 && <p className="dim" style={{ textAlign: 'center' }}>No matches yet. Start one and send the link to a friend.</p>}
      {mine.length > 0 && <div className="stack"><div className="hud">In progress</div>{mine.map((c) => <Row key={c.token} c={c} />)}</div>}
      {past.length > 0 && <div className="stack"><div className="hud">Finished</div>{past.map((c) => <Row key={c.token} c={c} />)}</div>}
      <div className="grow" />
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
    </div>
  )
}
