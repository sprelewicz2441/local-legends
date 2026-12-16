import { useEffect, useState } from 'react'
import { adminApi } from './adminApi'
import type { Breakdown, Metrics, MetricsGame } from './types'

const MODES = [{ v: '', t: 'All modes' }, { v: 'party', t: 'Party' }, { v: 'solo', t: 'Solo' }, { v: 'daily', t: 'Daily' }, { v: 'challenge', t: 'Challenge' }]
const modeLabel = (g: MetricsGame) => [g.mode, g.format === 'timed' ? `timed ${g.time_limit_s ?? ''}s` : null].filter(Boolean).join(' · ')
const RANGES = [{ v: '7', t: 'Last 7 days' }, { v: '30', t: 'Last 30 days' }, { v: '90', t: 'Last 90 days' }, { v: 'all', t: 'All time' }]
const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
const pct = (n: number | null) => (n == null ? '—' : `${Math.round(n * 100)}%`)
const num = (n: number | null) => (n == null ? '—' : n.toLocaleString())
const mins = (s: number | null) => (s == null ? '—' : `${Math.floor(s / 60)}m ${String(s % 60).padStart(2, '0')}s`)
const hour = (h: number) => `${h % 12 || 12}${h < 12 ? 'a' : 'p'}`
const when = (iso: string, zone: string) => new Date(iso).toLocaleString('en-US', { timeZone: zone, month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })
const place = (g: MetricsGame) => [g.city_name, g.region, g.country].filter(Boolean).join(', ') || g.timezone || '—'

function Stat({ label, value, hint }: { label: string; value: string; hint?: string }) {
  return <div className="card stat"><span className="statv">{value}</span><span className="statl">{label}</span>{hint && <span className="stath">{hint}</span>}</div>
}

/** Horizontal bars for a list of counts. */
function Bars({ title, data, empty = 'No data yet' }: { title: string; data: Breakdown; empty?: string }) {
  const max = Math.max(1, ...data.top.map((r) => r.count))
  return (
    <div className="card stack">
      <h2>{title}</h2>
      {data.top.length === 0 && <p className="dim">{empty}</p>}
      {data.top.map((r) => (
        <div key={r.label} className="bar"><span className="barl">{r.label}</span><span className="bart"><i style={{ width: `${(r.count / max) * 100}%` }} /></span><span className="barn">{r.count}</span></div>
      ))}
      {data.unknown > 0 && <p className="dim">+ {data.unknown} unknown</p>}
    </div>
  )
}

/** A column chart: one column per value, labelled underneath. */
function Columns({ title, values, labels, tip }: { title: string; values: number[]; labels: string[]; tip: (i: number, v: number) => string }) {
  const max = Math.max(1, ...values)
  return (
    <div className="card stack">
      <h2>{title}</h2>
      <div className="cols" role="img" aria-label={title}>
        {values.map((v, i) => (
          <span key={i} className="col" title={tip(i, v)}><i style={{ height: `${(v / max) * 100}%` }} />{labels[i] && <small>{labels[i]}</small>}</span>
        ))}
      </div>
    </div>
  )
}

export function MetricsPage() {
  const [days, setDays] = useState('30')
  const [mode, setMode] = useState('')
  const [data, setData] = useState<Metrics | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    let live = true
    setError('')
    adminApi<Metrics>(`/metrics?days=${days}${mode ? `&mode=${mode}` : ''}`).then((m) => { if (live) setData(m) }).catch((e) => { if (live) setError((e as Error).message) })
    return () => { live = false }
  }, [days, mode])

  const t = data?.totals
  const zone = data?.range.zone ?? 'America/New_York'
  const daily = data?.daily ?? []
  const step = Math.max(1, Math.ceil(daily.length / 8))

  return (
    <div className="stack">
      <div className="card wrap filters">
        <select className="input" aria-label="Date range" value={days} onChange={(e) => setDays(e.target.value)}>{RANGES.map((r) => <option key={r.v} value={r.v}>{r.t}</option>)}</select>
        <select className="input" aria-label="Game mode" value={mode} onChange={(e) => setMode(e.target.value)}>{MODES.map((r) => <option key={r.v} value={r.v}>{r.t}</option>)}</select>
        <span className="dim">Times are Buffalo time (ET). Players are people, not bots.</span>
      </div>
      <p className="err" role="alert">{error}</p>
      {!data && !error && <p className="dim">Loading…</p>}
      {data && t && (
        <>
          <div className="stats">
            <Stat label="Games created" value={num(t.games_created)} hint={`${pct(t.start_rate)} got started`} />
            <Stat label="Games finished" value={num(t.games_finished)} hint={`${pct(t.completion_rate)} of those started`} />
            <Stat label="Players" value={num(t.players)} hint={t.avg_players_per_game == null ? undefined : `${t.avg_players_per_game} per finished game`} />
            <Stat label="From Buffalo" value={pct(t.from_buffalo_pct)} hint={`${num(t.from_buffalo_players)} players`} />
            <Stat label="Avg final score" value={num(t.avg_score)} hint={`top score avg ${num(t.avg_top_score)}`} />
            <Stat label="Accuracy" value={pct(t.avg_accuracy)} hint="answers right" />
            <Stat label="Game length" value={mins(t.avg_duration_s)} hint="start to finish" />
          </div>

          <Columns title="Games per day" values={daily.map((d) => d.games)} labels={daily.map((d, i) => (i % step === 0 ? d.date.slice(5) : ''))}
            tip={(i, v) => `${daily[i].date}: ${v} games, ${daily[i].players} players`} />
          <div className="grid2">
            <Columns title="Time of day" values={data.hours} labels={data.hours.map((_, h) => (h % 3 === 0 ? hour(h) : ''))} tip={(i, v) => `${hour(i)}: ${v} games`} />
            <Columns title="Day of week" values={data.weekdays} labels={DAYS} tip={(i, v) => `${DAYS[i]}: ${v} games`} />
          </div>

          <div className="grid2">
            <Bars title="Country" data={data.countries} />
            <Bars title="Region / state" data={data.regions} />
            <Bars title="City" data={data.cities} />
            <Bars title="Time zone (from the browser)" data={data.timezones} />
            <Bars title="Cross-promo source (?ref=)" data={data.sources} empty="No tagged links yet. Add ?ref=name to a promo link." />
            <Bars title="Referring site" data={data.referrers} />
            <Bars title="Device" data={data.devices} />
            <Bars title="Game mode" data={data.modes} />
            <Bars title="Format (rounds or timed)" data={data.formats} empty="No games yet." />
            <Bars title="Time limit (timed games)" data={data.time_limits} empty="No timed games yet." />
            <Bars title="Difficulty" data={data.difficulties} empty="No games yet." />
          </div>
          <p className="dim">Location needs Cloudflare's visitor-location headers; where they're missing it shows as unknown and the time zone is the fallback.</p>

          <div className="card stack">
            <h2>Recent games</h2>
            <div className="gtable" role="table">
              <div className="grow-h" role="row"><span>When</span><span>Where</span><span>Mode</span><span>Players</span><span>Winner</span><span>Top</span><span>Length</span><span>Status</span></div>
              {data.recent_games.length === 0 && <p className="dim">No games in this range.</p>}
              {data.recent_games.map((g) => (
                <div key={g.id} className="grow-r" role="row">
                  <span>{when(g.created_at, zone)}</span>
                  <span>{place(g)}{g.from_buffalo && <span className="badge ok">Buffalo</span>}{g.source && <span className="badge">{g.source}</span>}</span>
                  <span>{modeLabel(g)}</span><span>{g.players}{g.bots ? ` +${g.bots} bots` : ''}</span>
                  <span>{g.winner ? `${g.winner}${g.tied ? ' (tie)' : ''}` : '—'}</span><span>{num(g.top_score)}</span><span>{mins(g.duration_s)}</span>
                  <span className={g.status === 'finished' ? 'ok' : 'dim'}>{g.status.replace('_', ' ')}</span>
                </div>
              ))}
            </div>
          </div>
        </>
      )}
    </div>
  )
}
