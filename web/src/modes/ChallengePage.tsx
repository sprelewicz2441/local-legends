import { useCallback, useEffect, useState } from 'react'
import { Link, useLocation, useNavigate, useParams } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import { copyLink, mailLink, saveRun, shareLink, smsLink } from '../lib/runs'
import type { Challenge, ChallengeRound, RunView } from '../lib/types'
import { inviteText as inviteMessage, inviteUrl, winShare } from '../lib/share'
import { visitorInfo } from '../lib/visitor'
import { ShareBar } from '../ui/ShareBar'
import { Button } from '../ui/Button'
import { PlayOnce } from '../ui/PlayOnce'
import { AccountBar } from './AccountBar'
import { fmtTime, type InviteMethod } from './options'

const POLL_MS = 15_000

function timeLeft(iso: string | null): string {
  if (!iso) return ''
  const ms = new Date(iso).getTime() - Date.now()
  if (ms <= 0) return 'time is up'
  const h = Math.floor(ms / 3_600_000)
  return h >= 1 ? `${h}h ${Math.floor((ms % 3_600_000) / 60_000)}m left` : `${Math.max(1, Math.floor(ms / 60_000))}m left`
}

/** "Best of 3 · 5 questions" or "Single round · 2:00 timed" */
export function rulesLine(c: Pick<Challenge, 'rounds_total' | 'format' | 'time_limit_seconds' | 'questions_per_round'>): string {
  const match = c.rounds_total === 1 ? 'Single round' : `Best of ${c.rounds_total}`
  return c.format === 'timed' ? `${match} · ${fmtTime(c.time_limit_seconds ?? 0)} timed` : `${match} · ${c.questions_per_round} questions`
}

function RoundRow({ r, c }: { r: ChallengeRound; c: Challenge }) {
  const them = (c.you === 'creator' ? c.opponent : c.creator)?.name ?? 'Friend'
  const done = r.status === 'done'
  const youWon = r.winner_id != null && ((c.you === 'creator' && r.winner_id === c.creator.id) || (c.you === 'opponent' && r.winner_id === c.opponent?.id))
  return (
    <li className="round card">
      <b>Round {r.number}</b>
      {done ? (
        <span>
          {r.your_score ?? 0} – {r.their_score ?? 0} · {r.winner_id == null ? 'Draw' : youWon ? 'You won' : `${them} won`}
          {c.format === 'timed' && <span className="dim"> ({r.your_correct ?? 0} vs {r.their_correct ?? 0} right)</span>}
        </span>
      ) : (
        <span className="dim">
          {r.you_done ? 'You played' : r.you_started ? 'In progress' : 'Not played'}{r.they_done ? ` · ${them} played` : ''} · {timeLeft(r.deadline_at) || 'no deadline yet'}
        </span>
      )}
    </li>
  )
}

/** One match: its status, round-by-round results, and the next thing you can do. Also the page a shared link opens. */
export function ChallengePage() {
  const { token = '' } = useParams()
  const city = useCity()
  const navState = useLocation().state as { invite?: InviteMethod; copied?: boolean } | null
  const chosen: InviteMethod = navState?.invite ?? 'share'
  const nav = useNavigate()
  const { user } = useAuth()
  const [c, setC] = useState<Challenge | null>(null)
  const [error, setError] = useState('')
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)

  const load = useCallback(() => {
    api<Challenge>(`/challenges/${token}`).then((x) => { setC(x); setError('') }).catch((e) => setError(e instanceof ApiError ? e.message : 'Could not load the match'))
  }, [token])
  useEffect(() => {
    if (user === undefined) return
    load()
    const t = setInterval(() => { if (!document.hidden) load() }, POLL_MS)
    return () => clearInterval(t)
  }, [load, user])

  const act = async (fn: () => Promise<unknown>, after?: () => void) => {
    setBusy(true); setNote('')
    try { await fn(); after?.() } catch (e) { setError(e instanceof ApiError ? e.message : 'Something went wrong') } finally { setBusy(false) }
  }
  const here = `/${city.slug}/c/${token}`
  const link = inviteUrl(city.slug, token)

  if (error && !c) return <div className="screen center"><h1>{error}</h1><Link className="dim" to={`/${city.slug}`}>Back</Link></div>
  if (!c || user === undefined) return <div className="screen center"><p className="dim">Loading…</p></div>

  const name = c.creator.name
  const them = (c.you === 'creator' ? c.opponent?.name ?? c.invited_name : c.creator.name) ?? 'your friend'

  const play = (n: number) => act(async () => {
    const run = await api<RunView>(`/challenges/${token}/rounds/${n}/start`, { visitor: visitorInfo() })
    saveRun({ id: run.id, token: run.token, back: here })
    nav(`/${city.slug}/run/${run.id}`)
  })
  const inviteText = inviteMessage(c.creator.name, city.name)
  const copy = () => act(async () => { setNote((await copyLink(link)) ? 'Link copied. Paste it anywhere.' : 'Could not copy. Select the link above instead.') })
  const share = () => act(async () => {
    const r = await shareLink(link, inviteText)
    if (r === 'copied') setNote('Link copied. Paste it in a text or message.')
  })
  const accept = () => act(async () => {
    const accepted = await api<Challenge>(`/challenges/${token}/accept`, { visitor: visitorInfo() })
    setC(accepted)
    setNote(`${accepted.creator.name} is now in your friends, so you can challenge them again any time.`)
  })
  const nudge = () => act(async () => { await api(`/challenges/${token}/nudge`, {}); setNote(`Reminder sent to ${them}.`); load() })
  const cancel = () => act(async () => { setC(await api<Challenge>(`/challenges/${token}/cancel`, {})) })

  // Not a player yet: preview of the invite.
  if (!c.you) {
    const closed = c.status !== 'open'
    return (
      <div className="screen">
        <AccountBar />
        <div className="logo" style={{ marginTop: 8 }}>Challenge<br /><span>from {name}</span></div>
        <div className="card stack" style={{ textAlign: 'center' }}>
          <p><b>{name}</b> {c.invited_you ? 'challenged you' : 'wants to play you head-to-head'}.</p>
          <p className="dim">{rulesLine(c)} · play whenever you like</p>
        </div>
        <div className="grow" />
        <p className="err" role="alert">{error}</p>
        {closed && <p className="dim" style={{ textAlign: 'center' }}>{c.status === 'active' ? 'Someone has already accepted this challenge.' : `This challenge is ${c.status}.`}</p>}
        {!closed && user && !c.can_accept && <p className="dim" style={{ textAlign: 'center' }}>This challenge was sent to someone else.</p>}
        {!closed && !user && (
          <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/signin?next=${encodeURIComponent(here)}`}>Sign in to accept</Link>
        )}
        {!closed && user && c.can_accept && <Button onClick={accept} disabled={busy}>Accept the challenge</Button>}
        <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
      </div>
    )
  }

  const rounds = c.rounds ?? []
  const open = rounds.find((r) => r.status === 'open')
  const finished = c.status === 'finished'
  const youWon = finished && c.winner && c.winner.id === (c.you === 'creator' ? c.creator.id : c.opponent?.id)
  return (
    <div className="screen">
      <AccountBar />
      <div className="hud"><span>vs {them}</span><span>{rulesLine(c)}</span></div>
      <div className="scoreboard card">
        <div><b>{c.your_wins ?? 0}</b><span>You</span></div>
        <div className="dash">–</div>
        <div><b>{c.their_wins ?? 0}</b><span>{them}</span></div>
      </div>
      {finished && <PlayOnce sound={!c.winner ? 'confirm' : youWon ? 'win' : 'lose'} />}
      {finished && <div className="pop">{c.winner ? (youWon ? 'You won the match!' : `${c.winner.name} won the match`) : 'The match ended level'}</div>}
      {c.status === 'cancelled' && <p className="dim" style={{ textAlign: 'center' }}>This challenge was cancelled.</p>}
      {c.status === 'expired' && <p className="dim" style={{ textAlign: 'center' }}>No one accepted in time, so this challenge expired.</p>}
      <ul className="rounds">{rounds.map((r) => <RoundRow key={r.number} r={r} c={c} />)}</ul>
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      {(note || (navState?.copied)) && <p className="dim" style={{ textAlign: 'center' }} role="status">{note || 'Link copied. Paste it in a text or message.'}</p>}
      {c.status === 'open' && c.you === 'creator' && c.invited_name && (
        <div className="card stack" style={{ textAlign: 'center' }}>
          <p>Waiting for <b>{c.invited_name}</b> to accept.</p>
          <p className="dim">We emailed them, and it's waiting in their games. You can play your round now.</p>
        </div>
      )}
      {c.status === 'open' && c.you === 'creator' && !c.invited_name && (
        <div className="card stack" style={{ textAlign: 'center' }}>
          <p>Send your friend the invite:</p>
          {(() => {
            const m = chosen
            const label = { text: 'Text it', share: 'Share it', copy: 'Copy link', email: 'Email it' }[m]
            const main = m === 'text' ? <a className="btn primary" href={smsLink(inviteText, link)}>{label}</a>
              : m === 'email' ? <a className="btn primary" href={mailLink(inviteText, link)}>{label}</a>
              : <Button onClick={m === 'copy' ? copy : share} disabled={busy}>{label}</Button>
            return <>
              {main}
              <p className="dim small">Or: {m !== 'text' && <a href={smsLink(inviteText, link)}>text</a>}{m !== 'share' && <> <button className="link" onClick={share}>share</button></>}{m !== 'copy' && <> <button className="link" onClick={copy}>copy link</button></>}{m !== 'email' && <> <a href={mailLink(inviteText, link)}>email</a></>}</p>
            </>
          })()}
          {c.invited_email && <p className="dim">We also emailed {c.invited_email}.</p>}
        </div>
      )}
      {c.my_turn && open && <Button onClick={() => play(open.number)} disabled={busy}>{open.you_started ? 'Continue' : 'Play'} round {open.number}</Button>}
      {!c.my_turn && c.status === 'active' && <p className="dim" style={{ textAlign: 'center' }}>Waiting for {them} to play round {open?.number}.</p>}
      {c.status === 'active' && !c.my_turn && c.can_nudge && <Button variant="alt" onClick={nudge} disabled={busy}>Remind {them}</Button>}
      {c.status === 'open' && c.you === 'creator' && <button className="link" onClick={cancel}>Cancel this challenge</button>}
      {finished && youWon && <ShareBar label="Share the win" message={winShare(city, c, them)} card={{
        place: city.name.split(',')[0], eyebrow: 'Match won', big: `${c.your_wins ?? 0}–${c.their_wins ?? 0}`, line: `I beat ${them}`,
      }} />}
      {finished && <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/challenge/new`}>{youWon ? 'New game' : 'Rematch: new game'}</Link>}
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}/challenge`}>My games</Link>
    </div>
  )
}
