import type { View } from '../lib/types'
import { useRemaining } from '../lib/useRemaining'
import { useCity } from '../lib/city'
import { CategoryIcon } from '../ui/CategoryIcon'
import { CountdownRing } from '../ui/CountdownRing'
import { Leaderboard } from '../ui/Leaderboard'
import { Podium } from '../ui/Podium'
import { Chip } from '../ui/Chip'
import { joinUrl } from '../lib/share'
import { QrCode } from '../ui/QrCode'
import { DoubleBanner } from '../ui/ScorePop'
import { Awards } from './screens'

export function TvLobby({ view }: { view: View }) {
  const { name } = useCity()
  const link = `${window.location.host}/${view.city_slug}/join/${view.code}`
  return (
    <div className="tv" style={{ textAlign: 'center', justifyContent: 'center' }}>
      <div className="logo">Local <span>Legends</span></div>
      <div className="hud" style={{ justifyContent: 'center' }}>{name}</div>
      <p className="dim">Join at <b style={{ color: 'var(--text)' }}>{link}</b> or scan</p>
      <div style={{ display: 'flex', gap: '4vw', alignItems: 'center', justifyContent: 'center' }}>
        <div className="code-big">{view.code}</div>
        <QrCode value={joinUrl(view.city_slug, view.code)} size={Math.max(120, Math.min(300, window.innerWidth * 0.16))} />
      </div>
      <div className="wrap" style={{ justifyContent: 'center' }}>
        {view.players?.map((p) => <Chip key={p.id} on={p.connected}>{p.name}</Chip>)}
      </div>
    </div>
  )
}

export function TvIntro({ view }: { view: View }) {
  return (
    <div className="tv" style={{ textAlign: 'center', justifyContent: 'center' }}>
      <div className="intro-title" style={{ fontSize: 'clamp(60px, 10vw, 200px)' }}>Ready?</div>
      <div className="hud" style={{ justifyContent: 'center' }}>{view.total} questions · {view.timing.question_ms / 1000} seconds each, more for long ones</div>
      <p className="dim">Quick answers and streaks score extra{(view.total ?? 0) >= 5 ? '. The last question counts double.' : '.'}</p>
    </div>
  )
}

export function TvQuestion({ view, offset }: { view: View; offset: number }) {
  const remaining = useRemaining(view.deadline_at, offset)
  return (
    <div className="tv">
      <div className="hud"><span>Room {view.code}</span><span>Q {(view.index ?? 0) + 1}/{view.total} · {view.answered_count}/{view.player_count} answered</span></div>
      {view.double && <DoubleBanner />}
      <div className="head">
        <CountdownRing remainingMs={remaining} totalMs={view.question_ms ?? view.timing.question_ms} size={Math.max(120, Math.min(260, window.innerWidth * 0.13))} />
        <div style={{ display: 'flex', gap: 16, alignItems: 'center' }}>
          <CategoryIcon name={view.topics?.[0]?.icon ?? 'pin'} size={48} />
          <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{view.prompt}</h1>
        </div>
      </div>
      <div className="answers">{view.options?.map((o) => <div key={o} className="ans">{o}</div>)}</div>
    </div>
  )
}

export function TvReveal({ view, offset }: { view: View; offset: number }) {
  const remaining = useRemaining(view.next_at, offset)
  const marks = Object.fromEntries((view.results ?? []).map((r) => [r.id, r.correct]))
  return (
    <div className="tv">
      <div className="hud"><span>Q {(view.index ?? 0) + 1}/{view.total}</span><span>{view.last ? 'Final results next' : `Next in ${Math.ceil(remaining / 1000)}`}</span></div>
      <div className="split">
        <div className="stack" style={{ gap: 24 }}>
          <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{view.prompt}</h1>
          <div className="answers">{view.options?.map((o) => <div key={o} className={`ans ${o === view.correct ? 'right' : 'dim'}`}>{o}</div>)}</div>
          {view.explanation && <div className="card blurb tvblurb"><p>{view.explanation}</p></div>}
        </div>
        <Leaderboard entries={view.leaderboard ?? []} marks={marks} limit={8} />
      </div>
    </div>
  )
}

export function TvFinal({ view }: { view: View }) {
  const board = view.leaderboard ?? []
  return (
    <div className="tv">
      <div className="hud" style={{ justifyContent: 'center' }}>Final results</div>
      <Podium entries={board} />
      <Awards awards={view.awards} />
      <Leaderboard entries={board.slice(3)} />
      <p className="dim" style={{ textAlign: 'center' }}>Host: tap “Play again” on your phone to go straight back to the lobby.</p>
    </div>
  )
}
