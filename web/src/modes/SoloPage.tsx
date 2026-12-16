import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import { loadBest, saveLastSolo, saveRun } from '../lib/runs'
import type { MyGames, RunView, SoloBest } from '../lib/types'
import { visitorInfo } from '../lib/visitor'
import { ConsoleLink, ConsoleList, ConsoleScreen, ConsoleStepper, type Option } from '../ui/console'
import { CategoryScreen } from './CategoryScreen'
import { categorySummary, DIFFICULTY_OPTIONS, FORMAT_HINT, FORMAT_OPTIONS, fmtTime, TIME_OPTIONS, type Format } from './options'

const COUNT_OPTIONS: Option<number>[] = [5, 10, 15, 20].map((n) => ({ value: n, label: `${n} questions` }))

/** Solo setup: pick how to play, then go. Rounds = a fixed set of questions; Timed = as many as you can before the clock ends. */
export function SoloPage() {
  const city = useCity()
  const nav = useNavigate()
  const { user } = useAuth()
  const [view, setView] = useState<'setup' | 'categories'>('setup')
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [format, setFormat] = useState<Format>('rounds')
  const [seconds, setSeconds] = useState(120)
  const [count, setCount] = useState(10)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [server, setServer] = useState<MyGames['solo'] | null>(null)

  useEffect(() => {
    if (!user) return
    api<MyGames>('/me/games').then((g) => setServer(g.solo)).catch(() => undefined)
  }, [user])

  const timed = format === 'timed'
  const mine = loadBest(city.slug, timed ? seconds : null)
  const theirs: SoloBest | null | undefined = timed ? server?.timed_best?.[String(seconds)] : server?.best
  const best = theirs && (!mine || theirs.score > mine.score) ? theirs : mine

  const start = async () => {
    setBusy(true); setError('')
    try {
      const settings = timed ? { topic_slugs: topics, difficulty, format: 'timed', time_limit_s: seconds } : { topic_slugs: topics, difficulty, count }
      const run = await api<RunView>(`/cities/${city.slug}/solo`, { settings, visitor: visitorInfo() })
      saveLastSolo(city.slug, settings)
      saveRun({ id: run.id, token: run.token, back: `/${city.slug}/solo` })
      nav(`/${city.slug}/run/${run.id}`)
    } catch (e) { setError(e instanceof ApiError ? e.message : 'Could not start. Try again.'); setBusy(false) }
  }

  if (view === 'categories') return <CategoryScreen topics={city.topics} selected={topics} onChange={setTopics} onDone={() => setView('setup')} />
  return (
    <ConsoleScreen eyebrow={`Solo · ${city.name}`} title="Game setup" onBack={() => nav(`/${city.slug}`)} error={error}
      aside={best ? <>Your best: <b>{best.score}</b> pts · {best.correct}/{best.total} right</> : 'Beat your own best score'}
      primary={{ label: busy ? 'Starting…' : 'Start', onClick: start, disabled: busy }}>
      <ConsoleList label="Game settings">
        <ConsoleStepper label="Mode" hint={FORMAT_HINT} options={FORMAT_OPTIONS} value={format} onChange={setFormat} />
        {timed
          ? <ConsoleStepper label="Time" hint="How long you get. Every right answer scores; harder questions are worth a little extra." options={TIME_OPTIONS.map((o) => ({ ...o, label: fmtTime(o.value) }))} value={seconds} onChange={setSeconds} />
          : <ConsoleStepper label="Questions" hint="How many questions in this game." options={COUNT_OPTIONS} value={count} onChange={setCount} />}
        <ConsoleLink label="Categories" value={categorySummary(city.topics, topics)} hint="Choose which topics to be asked about." onClick={() => setView('categories')} />
        <ConsoleStepper label="Difficulty" hint="Mixed starts easy and builds to a hard finish. Harder questions score more." options={DIFFICULTY_OPTIONS} value={difficulty} onChange={setDifficulty} />
      </ConsoleList>
    </ConsoleScreen>
  )
}
