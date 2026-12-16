import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { api } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import type { ChallengeSummary, MyGames } from '../lib/types'
import { play } from '../lib/sfx'
import { GamepadIcon } from '../ui/menuIcons'
import { AccountBar } from './AccountBar'
import { fmtTime } from './options'

function rules(c: ChallengeSummary): string {
  const match = c.rounds_total === 1 ? 'Single round' : `Best of ${c.rounds_total}`
  return c.format === 'timed' ? `${match} · ${fmtTime(c.time_limit_seconds ?? 0)} timed` : `${match} · ${c.questions_per_round} questions`
}

function line(c: ChallengeSummary): string {
  const other = c.you === 'creator' ? c.opponent?.name ?? c.invited_name : c.creator.name
  if (c.status === 'open') return c.invited_name ? `Waiting for ${c.invited_name} to accept` : 'Waiting for a friend to accept'
  if (c.status === 'cancelled' || c.status === 'expired') return c.status
  const score = `${c.your_wins ?? 0}–${c.their_wins ?? 0}`
  if (c.status === 'finished') {
    if (!c.winner) return `Level ${score}`
    const youWon = c.winner.id === (c.you === 'creator' ? c.creator.id : c.opponent?.id)
    return `${youWon ? 'You won' : `${c.winner.name} won`} ${score}`
  }
  return c.my_turn ? `Your turn · ${score}` : `Waiting for ${other} · ${score}`
}

/** My games: invites and matches (your turn first), with a big New Game button. */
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
  const base = `/${city.slug}`
  const newGame = (
    <Link className="c-row c-hero" onClick={() => play('confirm')} to={user ? `${base}/challenge/new` : `${base}/signin?next=${encodeURIComponent(`${base}/challenge/new`)}`}>
      <span className="c-menu-icon"><GamepadIcon /></span>
      <span className="c-menu-text"><b>New game</b><span>Challenge a friend: rounds or timed</span></span>
      <span className="c-menu-go" aria-hidden>›</span>
    </Link>
  )
  if (!user) {
    return (
      <div className="screen console">
        <AccountBar />
        <header className="c-head"><span className="c-eyebrow">Challenge · {city.name}</span><h1 className="c-title">Play a friend</h1></header>
        <p className="dim" style={{ textAlign: 'center' }}>Head-to-head, a few rounds or against the clock, whenever you each have a minute. Sign in so the game can find you again.</p>
        {newGame}
        <div className="grow" />
        <footer className="c-prompts"><Link className="c-prompt back" to={base}><span className="c-glyph" aria-hidden>B</span>Back</Link><span /></footer>
      </div>
    )
  }
  const invites = games?.invites ?? []
  const history = games?.history ?? []
  const mine = (games?.challenges ?? []).filter((c) => c.status === 'open' || c.status === 'active')
  const past = (games?.challenges ?? []).filter((c) => !(c.status === 'open' || c.status === 'active'))
  const Row = ({ c, invite }: { c: ChallengeSummary; invite?: boolean }) => (
    <Link to={`${base}/c/${c.token}`} onClick={() => play('select')} className={`c-row c-game${c.my_turn || invite ? ' turn' : ''}`}>
      <span className="c-label">{invite ? `${c.creator.name} challenged you` : `vs ${c.you === 'creator' ? c.opponent?.name ?? c.invited_name ?? 'a friend' : c.creator.name}`}</span>
      <span className="c-control dim">{invite ? 'Accept ›' : '›'}</span>
      <span className="c-sub">{invite ? rules(c) : line(c)}{!invite && ` · ${rules(c)}`}</span>
    </Link>
  )
  return (
    <div className="screen console">
      <AccountBar />
      <header className="c-head"><span className="c-eyebrow">Challenge · {city.name}</span><h1 className="c-title">My games</h1></header>
      {newGame}
      <p className="err" role="alert">{error}</p>
      {invites.length > 0 && <section className="c-section"><h2 className="c-section-title">Invites</h2><div className="c-list">{invites.map((c) => <Row key={c.token} c={c} invite />)}</div></section>}
      {mine.length > 0 && <section className="c-section"><h2 className="c-section-title">In progress</h2><div className="c-list">{mine.map((c) => <Row key={c.token} c={c} />)}</div></section>}
      {past.length > 0 && <section className="c-section"><h2 className="c-section-title">Finished</h2><div className="c-list">{past.map((c) => <Row key={c.token} c={c} />)}</div></section>}
      {history.length > 0 && (
        <section className="c-section"><h2 className="c-section-title">Scores</h2>
          <div className="c-list">{history.map((h) => {
            const body = (
              <>
                <span className="c-label">{h.mode}</span>
                <span className="c-control">{h.score}</span>
                <span className="c-sub">{h.detail} · {h.correct}/{h.total} right · {new Date(h.finished_at).toLocaleDateString()}{h.reviewable ? '' : ' · answers after your opponent plays'}</span>
              </>
            )
            return h.reviewable
              ? <Link key={h.id} to={`${base}/games/${h.id}`} onClick={() => play('select')} className="c-row c-game">{body}</Link>
              : <div key={h.id} className="c-row c-game">{body}</div>
          })}</div>
        </section>
      )}
      {games && invites.length + mine.length + past.length === 0 && history.length === 0 && <p className="dim" style={{ textAlign: 'center' }}>No games yet. Start one and send it to a friend.</p>}
      <div className="grow" />
      <footer className="c-prompts"><Link className="c-prompt back" to={base}><span className="c-glyph" aria-hidden>B</span>Back</Link><span /></footer>
    </div>
  )
}
