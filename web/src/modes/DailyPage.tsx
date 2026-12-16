import { useEffect, useState } from 'react'
import { Link, Navigate, useNavigate } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useCity } from '../lib/city'
import { useDaily } from '../lib/useDaily'
import { countdown, loadDaily, localStreak, recordDaily, saveDaily } from '../lib/daily'
import { play } from '../lib/sfx'
import { dailyCard, dailyShare } from '../lib/share'
import { saveRun } from '../lib/runs'
import type { RunView } from '../lib/types'
import { visitorInfo } from '../lib/visitor'
import { Button } from '../ui/Button'
import { ShareBar } from '../ui/ShareBar'
import { RunRecap } from './RunPlayer'

/** /:city/daily: the intro. If today's is already started or done, goes straight to it. */
export function DailyPage() {
  const city = useCity()
  const nav = useNavigate()
  const info = useDaily(city.slug)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  if (info === undefined) return <div className="screen center"><p className="dim">Loading…</p></div>
  if (info === null) return <div className="screen center"><h1>Could not load today’s challenge</h1><Link className="dim" to={`/${city.slug}`}>Back</Link></div>

  const back = `/${city.slug}/daily`
  const local = loadDaily(city.slug, info.date)
  const mine = info.run ?? null
  if (mine) {
    saveRun({ id: mine.id, token: mine.token, back })
    saveDaily(city.slug, { date: info.date, id: mine.id, token: mine.token, done: mine.phase === 'finished' })
    return <Navigate to={`/${city.slug}/run/${mine.id}`} replace />
  }
  if (local) {
    saveRun({ id: local.id, token: local.token, back })
    return <Navigate to={`/${city.slug}/run/${local.id}`} replace />
  }

  const streak = info.streak ?? localStreak(city.slug, info.date)
  const start = async () => {
    setBusy(true); setError('')
    try {
      const run = await api<RunView>(`/cities/${city.slug}/daily/start`, { visitor: visitorInfo() })
      saveRun({ id: run.id, token: run.token, back })
      saveDaily(city.slug, { date: info.date, id: run.id, token: run.token })
      play('confirm')
      nav(`/${city.slug}/run/${run.id}`)
    } catch (e) { setError(e instanceof ApiError ? e.message : 'Could not start today’s challenge.'); setBusy(false) }
  }
  return (
    <div className="screen center">
      <div className="hud" style={{ justifyContent: 'center' }}>Daily #{info.number}</div>
      <div className="intro-title" style={{ fontSize: 'clamp(30px, 8vw, 52px)' }}>Today’s {city.name.split(',')[0]} five</div>
      <div className="card stack" style={{ textAlign: 'center' }}>
        <p>Everyone gets the <b>same {info.count} questions</b> today. One try, easy to hard, and the last one is worth double.</p>
        {streak > 0 && <p><b>🔥 {streak} day streak</b>. Play today to keep it.</p>}
        {info.players > 0 && <p className="dim">{info.players} {info.players === 1 ? 'person has' : 'people have'} played so far today.</p>}
      </div>
      <div className="grow" />
      <p className="err" role="alert">{error}</p>
      <Button variant="hot" onClick={start} disabled={busy}>Play today’s challenge</Button>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
    </div>
  )
}

/** Time left until the next daily, ticking each second. */
function NextDaily({ at }: { at: number }) {
  const [now, setNow] = useState(() => Date.now())
  useEffect(() => { const t = setInterval(() => setNow(Date.now()), 1000); return () => clearInterval(t) }, [])
  return <p className="dim" style={{ textAlign: 'center' }}>Next daily in <b>{countdown(at - now)}</b></p>
}

/** The finished daily: score, streak, how it compares, and the share button. */
export function DailyDone({ run }: { run: RunView }) {
  const city = useCity()
  const s = run.summary
  const d = run.daily
  const [streak] = useState(() => (d ? (d.streak ?? recordDaily(city.slug, d.date)) : 0))
  useEffect(() => {
    if (!d) return
    if (d.streak == null) recordDaily(city.slug, d.date)
    saveDaily(city.slug, { date: d.date, id: run.id, token: run.token, done: true })
  }, [city.slug, d, run.id, run.token])
  useEffect(() => { play('win') }, [])
  if (!s || !d) return null
  const place = city.name.split(',')[0]
  return (
    <div className="screen">
      <div className="hud" style={{ justifyContent: 'center' }}>Daily #{d.number} · {place}</div>
      <div className="intro-title">{s.score}</div>
      <p style={{ textAlign: 'center' }}>You got <b>{s.correct_count}</b> of <b>{s.total}</b> right.</p>
      {streak > 0 && <div className="pop">🔥 {streak} day streak</div>}
      {d.beat_pct != null
        ? <p style={{ textAlign: 'center' }}>You beat <b>{d.beat_pct}%</b> of {place} players today.</p>
        : <p className="dim" style={{ textAlign: 'center' }}>{d.players} {d.players === 1 ? 'person has' : 'people have'} played today.</p>}
      <ShareBar message={dailyShare(city, d.number, s, streak)} card={dailyCard(city, d.number, s)} />
      {d.top.length > 1 && (
        <div className="card stack">
          <div className="hud"><span>Today’s top scores</span></div>
          <ol className="recap">{d.top.map((t, i) => <li key={i}><span className="rq2">{t.name ?? 'Guest'}</span><span className="dim">{t.score}</span></li>)}</ol>
        </div>
      )}
      <RunRecap run={run} />
      <NextDaily at={d.next_at} />
      <div className="grow" />
      <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/solo`}>Play Solo</Link>
      <Link className="btn alt" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city.slug}/challenge/new`}>Challenge a friend</Link>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back to start</Link>
    </div>
  )
}
