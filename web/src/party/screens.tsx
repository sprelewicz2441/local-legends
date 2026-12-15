import { useEffect, useState } from 'react'
import type { View } from '../lib/types'
import { useRemaining } from '../lib/useRemaining'
import { useCity } from '../lib/city'
import { Button } from '../ui/Button'
import { Chip } from '../ui/Chip'
import { CategoryIcon } from '../ui/CategoryIcon'
import { CountdownRing } from '../ui/CountdownRing'
import { Leaderboard } from '../ui/Leaderboard'
import { Podium } from '../ui/Podium'
import { QrCode } from '../ui/QrCode'
import { DoubleBanner, ScorePop } from '../ui/ScorePop'
import { play } from '../lib/sfx'
import { PlayOnce } from '../ui/PlayOnce'
import { ShareBar } from '../ui/ShareBar'
import { joinUrl, partyShare } from '../lib/share'

const LETTERS = ['A', 'B', 'C', 'D']

function SettingsChips({ view }: { view: View }) {
  const { topics } = useCity()
  const chosen = view.settings.topics
  const shown = chosen.length ? topics.filter((t) => chosen.includes(t.slug)) : topics
  return (
    <div className="wrap">
      {shown.map((t) => <Chip key={t.slug} on><CategoryIcon name={t.icon} size={16} />{t.name}</Chip>)}
      <Chip>{view.settings.count} questions</Chip>
      <Chip>{view.settings.difficulty}</Chip>
    </div>
  )
}

export function LobbyScreen({ view, onStart, error }: { view: View; onStart: () => void; error: string | null }) {
  const link = `${window.location.origin}/${view.city_slug}/join/${view.code}`
  const tv = `/${view.city_slug}/tv/${view.code}`
  return (
    <div className="screen">
      <div className="hud"><span>Room</span><span>{view.players?.length} players</span></div>
      <div className="code-big" aria-label={`Room code ${view.code.split('').join(' ')}`}>{view.code}</div>
      <QrCode value={joinUrl(view.city_slug, view.code)} size={132} />
      <p className="dim" style={{ textAlign: 'center', wordBreak: 'break-all' }}>{link}</p>
      <SettingsChips view={view} />
      <div className="card"><ol className="lb-list">
        {view.players?.map((p) => (
          <li key={p.id} className="lb"><span className="n">{p.id === view.host_id ? '★' : '•'}</span><span className="name">{p.name}</span>
            {!p.connected && <span className="dim" style={{ marginLeft: 'auto' }}>away</span>}</li>
        ))}
      </ol></div>
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      {view.is_host
        ? <Button variant="hot" onClick={onStart}>Start · {view.settings.count} questions</Button>
        : <p className="dim" style={{ textAlign: 'center' }}>Waiting for the host to start…</p>}
      <a className="dim" style={{ textAlign: 'center' }} href={tv} target="_blank" rel="noreferrer">Open shared-screen view ↗</a>
    </div>
  )
}

export function IntroScreen({ view }: { view: View }) {
  return (
    <div className="screen center">
      <div className="hud" style={{ gap: 12 }}>Get ready</div>
      <div className="intro-title">Ready?</div>
      <div className="hud">{view.total} questions · {view.timing.question_ms / 1000} seconds each</div>
      <p className="dim" style={{ textAlign: 'center', maxWidth: 320 }}>Quick answers and streaks score extra{(view.total ?? 0) >= 5 ? '. The last question counts double.' : '.'}</p>
    </div>
  )
}

export function QuestionScreen({ view, offset, onAnswer }: { view: View; offset: number; onAnswer: (choice: string) => void }) {
  const [picked, setPicked] = useState<string | null>(view.locked ?? null)
  const remaining = useRemaining(view.deadline_at, offset)
  const open = !picked && remaining > 0
  const icon = view.topics?.[0]?.icon ?? 'pin'
  const choose = (o: string) => { if (!open) return; play('select'); setPicked(o); onAnswer(o) }
  const secsLeft = Math.ceil(remaining / 1000)
  useEffect(() => { if (!picked && secsLeft > 0 && secsLeft <= 3) play('tick') }, [secsLeft, picked])
  useEffect(() => { if (!picked && remaining === 0) play('timesup') }, [remaining, picked])
  const streak = view.streak ?? 0
  return (
    <div className="screen">
      <div className="hud"><span><CategoryIcon name={icon} size={16} /> Q {(view.index ?? 0) + 1}/{view.total}{streak >= 2 && <b className="flame" style={{ marginLeft: 8 }}>🔥 {streak}</b>}</span><span>{view.me?.score ?? 0} pts</span></div>
      {view.double && <DoubleBanner />}
      <CountdownRing remainingMs={remaining} totalMs={view.timing.question_ms} />
      <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{view.prompt}</h1>
      <div className="answers">
        {view.options?.map((o, i) => (
          <button key={o} className={`ans${picked === o ? ' lock' : ''}`} disabled={!open} onClick={() => choose(o)}>
            <i>{LETTERS[i]}</i>{o}
          </button>
        ))}
      </div>
      <p className="dim" style={{ textAlign: 'center' }} aria-live="polite">
        {picked ? `Locked in · ${view.answered_count ?? 0}/${view.player_count ?? 0} answered` : remaining === 0 ? 'Time’s up' : ' '}
      </p>
    </div>
  )
}

export function RevealScreen({ view, offset }: { view: View; offset: number }) {
  const remaining = useRemaining(view.next_at, offset)
  const r = view.result
  return (
    <div className="screen">
      <div className="hud"><span>Q {(view.index ?? 0) + 1}/{view.total}</span><span>{view.last ? 'Final results next' : `Next in ${Math.ceil(remaining / 1000)}`}</span></div>
      <h1 className="q" style={{ textTransform: 'none', letterSpacing: 0, fontFamily: 'var(--font-body)' }}>{view.prompt}</h1>
      <div className="answers">
        {view.options?.map((o, i) => {
          const cls = o === view.correct ? 'right' : o === r?.choice ? 'wrong' : 'dim'
          return (
            <div key={o} className={`ans ${cls}`} style={{ cursor: 'default' }}>
              <i>{LETTERS[i]}</i>{o}
              {o === r?.choice && <span className="you">YOU</span>}
              {o === view.correct && <span className="mk" aria-label="correct answer">✓</span>}
              {o !== view.correct && o === r?.choice && <span className="mk" aria-label="your answer, wrong">✗</span>}
            </div>
          )
        })}
      </div>
      <PlayOnce sound={r?.correct ? 'correct' : 'wrong'} />
      {r?.correct ? <ScorePop base={r.base} bonus={r.bonus} streakBonus={r.streak_bonus} multiplier={r.multiplier} streak={r.streak} /> : <div className="pop miss">{r?.choice ? 'Not quite' : 'No answer'}</div>}
      {(view.explanation || view.source_url) && (
        <div className="card blurb">
          {view.explanation && <p>{view.explanation}</p>}
          {view.source_url && <a href={view.source_url} target="_blank" rel="noopener noreferrer">Read the source ↗</a>}
        </div>
      )}
      <Leaderboard entries={view.leaderboard ?? []} meId={view.me?.id} limit={5} />
    </div>
  )
}

export function FinalScreen({ view, onHome, onRematch, error }: { view: View; onHome: () => void; onRematch?: () => void; error?: string | null }) {
  const board = view.leaderboard ?? []
  const city = useCity()
  const rank = view.me?.rank ?? null
  return (
    <div className="screen">
      <PlayOnce sound={view.me && view.me.rank !== null && view.me.rank <= 3 ? 'win' : 'confirm'} />
      <div className="hud" style={{ justifyContent: 'center' }}>Final results</div>
      <Podium entries={board} />
      {view.me && <p style={{ textAlign: 'center' }}>You finished <b>#{view.me.rank}</b> with <b>{view.me.score}</b> points</p>}
      <Awards awards={view.awards} />
      <Leaderboard entries={board} meId={view.me?.id} />
      {view.me && rank !== null && board.length > 1 && (
        <ShareBar label={rank === 1 ? 'Share your win' : 'Share your result'} message={partyShare(city, rank, board.length, view.me.score)} card={{
          place: city.name.split(',')[0], eyebrow: rank === 1 ? 'Party winner' : `Finished #${rank} of ${board.length}`,
          big: view.me.score.toLocaleString('en-US'), line: rank === 1 ? 'points · 1st place' : 'points',
        }} />
      )}
      <p className="err" role="alert">{error}</p>
      {view.is_host
        ? <Button variant="hot" onClick={onRematch}>Play again</Button>
        : <p className="dim" style={{ textAlign: 'center' }}>The host can start another game with the same group.</p>}
      <Button variant="alt" onClick={onHome}>Back to start</Button>
    </div>
  )
}

export function Awards({ awards }: { awards?: import('../lib/types').Award[] }) {
  if (!awards?.length) return null
  return (
    <div className="awards">
      {awards.map((a) => (
        <div key={a.key} className="award"><span className="t">{a.title}</span><span className="who">{a.name}</span><span className="d">{a.detail}</span></div>
      ))}
    </div>
  )
}
