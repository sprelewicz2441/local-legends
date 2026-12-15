import { useEffect, useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useCity } from '../lib/city'
import { loadBest, loadRun, recordBest } from '../lib/runs'
import type { RunView } from '../lib/types'
import { Button } from '../ui/Button'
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
        <div className="screen">
          <div className="hud" style={{ justifyContent: 'center' }}>Turn complete</div>
          <div className="intro-title">{run.summary?.score}</div>
          <p style={{ textAlign: 'center' }}>You got <b>{run.summary?.correct_count}</b> of <b>{run.summary?.total}</b> right.</p>
          <p className="dim" style={{ textAlign: 'center' }}>Your opponent's score appears once they've played this round too.</p>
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

function SoloDone({ run, city }: { run: RunView; city: string }) {
  const [before] = useState(() => loadBest(city)) // read once, before this result is saved
  const isBest = !before || (run.summary?.score ?? 0) > before.score
  useEffect(() => { recordBest(city, run) }, [city, run])
  return (
    <div className="screen">
      <div className="hud" style={{ justifyContent: 'center' }}>Final score</div>
      <div className="intro-title">{run.summary?.score}</div>
      <p style={{ textAlign: 'center' }}>You got <b>{run.summary?.correct_count}</b> of <b>{run.summary?.total}</b> right.</p>
      {isBest
        ? <div className="pop">{before ? 'New personal best!' : 'First score on the board'}</div>
        : before && <p className="dim" style={{ textAlign: 'center' }}>Your best: {before.score} ({before.correct}/{before.total})</p>}
      <RunRecap run={run} />
      <div className="grow" />
      <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city}/solo`}>Play again</Link>
      <Link className="btn alt" style={{ textAlign: 'center', textDecoration: 'none' }} to={`/${city}`}>Back to start</Link>
    </div>
  )
}
