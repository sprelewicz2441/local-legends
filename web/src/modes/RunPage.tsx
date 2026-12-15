import { useEffect, useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useCity } from '../lib/city'
import { play } from '../lib/sfx'
import { PlayOnce } from '../ui/PlayOnce'
import { loadBest, loadRun, recordBest } from '../lib/runs'
import type { RunView } from '../lib/types'
import { Button } from '../ui/Button'
import { ShareBar } from '../ui/ShareBar'
import { soloShare } from '../lib/share'
import { fmtTime } from './options'
import { RunPlayer, RunRecap } from './RunPlayer'
import { useNavigate } from 'react-router-dom'

/** /:city/run/:id: plays a Solo game or a Challenge turn, then shows the right "done" screen. */
export function RunPage() {
  const { id = '' } = useParams()
  const city = useCity()
  const saved = loadRun(id)
  const nav = useNavigate()
  if (!saved) return <Navigate to={`/${city.slug}`} replace />

  const finished = (run: RunView) => {
    if (run.kind === 'challenge') {
      return (
        <div className="screen"><PlayOnce sound="confirm" />
          <div className="hud" style={{ justifyContent: 'center' }}>{run.summary?.timed ? 'Time’s up!' : 'Turn complete'}</div>
          <div className="intro-title">{run.summary?.score}</div>
          <Result run={run} />
          <p className="dim" style={{ textAlign: 'center' }}>The match page shows how you did against your opponent once you've both played this round.</p>
          <RunRecap run={run} />
          <div className="grow" />
          <Button onClick={() => nav(saved.back)}>Back to the match</Button>
        </div>
      )
    }
    return <SoloDone run={run} city={city.slug} />
  }
  return <RunPlayer runId={saved.id} token={saved.token} onFinished={finished} />
}

/** "You got 6 of 10 right" or, for a timed run, "6 right in 2:00". */
function Result({ run }: { run: RunView }) {
  const s = run.summary
  if (!s) return null
  return s.timed
    ? <p style={{ textAlign: 'center' }}><b>{s.correct_count}</b> right in <b>{fmtTime(s.time_limit_s ?? 0)}</b> ({s.total} answered).</p>
    : <p style={{ textAlign: 'center' }}>You got <b>{s.correct_count}</b> of <b>{s.total}</b> right.</p>
}

function SoloDone({ run, city }: { run: RunView; city: string }) {
  const cityInfo = useCity()
  const limit = run.summary?.timed ? run.summary.time_limit_s : null
  const [before] = useState(() => loadBest(city, limit)) // read once, before this result is saved
  const isBest = !before || (run.summary?.score ?? 0) > before.score
  useEffect(() => { recordBest(city, run) }, [city, run])
  useEffect(() => { play(isBest ? 'win' : 'confirm') }, [isBest])
  return (
    <div className="screen">
      <div className="hud" style={{ justifyContent: 'center' }}>{limit ? 'Time’s up!' : 'Final score'}</div>
      <div className="intro-title">{run.summary?.score}</div>
      <Result run={run} />
      {isBest
        ? <div className="pop">{before ? 'New personal best!' : 'First score on the board'}</div>
        : before && <p className="dim" style={{ textAlign: 'center' }}>Your best: {before.score} ({before.correct}{limit ? ' right' : `/${before.total}`})</p>}
      {run.summary && <ShareBar message={soloShare(cityInfo, run.summary)} card={{
        place: cityInfo.name.split(',')[0], eyebrow: limit ? 'Time’s up' : 'Final score', big: run.summary.score.toLocaleString('en-US'),
        line: limit ? `${run.summary.correct_count} right in ${fmtTime(limit ?? 0)}` : `${run.summary.correct_count} of ${run.summary.total} right`,
        grid: run.summary.answers.map((a) => a.correct),
      }} />}
      <RunRecap run={run} />
      <div className="grow" />
      <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city}/solo`}>Play again</Link>
      <Link className="btn alt" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city}/challenge/new`}>Challenge a friend</Link>
      <Link className="btn alt" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city}`}>Back to start</Link>
    </div>
  )
}
