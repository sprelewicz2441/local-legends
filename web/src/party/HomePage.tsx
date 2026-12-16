import { useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { api } from '../lib/api'
import { saveSession } from '../lib/session'
import type { RoomSession } from '../lib/types'
import { useCity } from '../lib/city'
import { visitorInfo } from '../lib/visitor'
import { ConsoleLink, ConsoleList, ConsoleScreen, ConsoleStepper, ConsoleText, type Option } from '../ui/console'
import { CategoryScreen } from '../modes/CategoryScreen'
import { categorySummary, DIFFICULTY_OPTIONS } from '../modes/options'

const COUNT_OPTIONS: Option<number>[] = [5, 10, 15, 20].map((n) => ({ value: n, label: `${n} questions` }))

/** Party: host a room or join one. Also the landing page for a shared join link (a room code in the URL). */
export function HomePage() {
  const city = useCity()
  const { code: urlCode } = useParams()
  const nav = useNavigate()
  const [view, setView] = useState<'menu' | 'host' | 'join' | 'categories'>(urlCode ? 'join' : 'menu')
  const [code, setCode] = useState(urlCode?.toUpperCase() ?? '')
  const [name, setName] = useState('')
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [count, setCount] = useState(10)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const go = async (fn: () => Promise<RoomSession>) => {
    setBusy(true); setError('')
    try {
      const s = await fn()
      saveSession(s)
      nav(`/${city.slug}/play/${s.code}`)
    } catch (e) {
      setError((e as Error).message); setBusy(false)
    }
  }
  const host = () => go(() => api<RoomSession>(`/cities/${city.slug}/rooms`, { name, settings: { topics, difficulty, count }, visitor: visitorInfo() }))
  const join = () => go(() => api<RoomSession>(`/cities/${city.slug}/rooms/${code.trim().toUpperCase()}/players`, { name, visitor: visitorInfo() }))
  const leave = () => { setError(''); if (view === 'menu' || urlCode) nav(`/${city.slug}`); else setView('menu') }

  if (view === 'categories') return <CategoryScreen topics={city.topics} selected={topics} onChange={setTopics} onDone={() => setView('host')} />
  if (view === 'menu') {
    return (
      <ConsoleScreen eyebrow={city.name} title="Party" onBack={leave} aside="Everyone plays on their own phone. One screen shows the questions.">
        <ConsoleList label="Party">
          <ConsoleLink label="Host a game" value="" hint="Start a room. Put the questions on a big screen and share the code." onClick={() => setView('host')} />
          <ConsoleLink label="Join a game" value="" hint="Got a four-letter room code? Enter it here." onClick={() => setView('join')} />
        </ConsoleList>
      </ConsoleScreen>
    )
  }
  if (view === 'host') {
    return (
      <ConsoleScreen eyebrow={`Party · ${city.name}`} title="Host a game" onBack={leave} error={error}
        primary={{ label: busy ? 'Creating…' : 'Create room', onClick: host, disabled: busy || !name.trim() }}>
        <ConsoleList label="Room settings">
          <ConsoleText label="Your name" value={name} onChange={setName} maxLength={16} placeholder="Display name" autoComplete="nickname" autoFocus hint="This is what everyone sees on the leaderboard." />
          <ConsoleLink label="Categories" value={categorySummary(city.topics, topics)} hint="Choose which topics the room is asked about." onClick={() => setView('categories')} />
          <ConsoleStepper label="Difficulty" hint="Mixed starts easy and builds to a hard finish." options={DIFFICULTY_OPTIONS} value={difficulty} onChange={setDifficulty} />
          <ConsoleStepper label="Questions" hint="How many questions in the game." options={COUNT_OPTIONS} value={count} onChange={setCount} />
        </ConsoleList>
      </ConsoleScreen>
    )
  }
  return (
    <ConsoleScreen eyebrow={`Party · ${city.name}`} title="Join a game" onBack={leave} error={error}
      primary={{ label: busy ? 'Joining…' : 'Join game', onClick: join, disabled: busy || !name.trim() || code.length < 4 }}>
      <ConsoleList label="Join">
        <ConsoleText label="Room code" value={code} onChange={setCode} maxLength={4} placeholder="ABCD" upper hint="The four letters on the host's screen." />
        <ConsoleText label="Your name" value={name} onChange={setName} maxLength={16} placeholder="Display name" autoComplete="nickname" autoFocus={!!urlCode} hint="This is what everyone sees on the leaderboard." />
      </ConsoleList>
    </ConsoleScreen>
  )
}
