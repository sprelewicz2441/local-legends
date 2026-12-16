import { useEffect, useState } from 'react'
import { Navigate, useNavigate } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'
import type { Challenge, Friend } from '../lib/types'
import { copyLink, mailLink, shareLink, smsLink } from '../lib/runs'
import { inviteText, inviteUrl } from '../lib/share'
import { visitorInfo } from '../lib/visitor'
import { Button } from '../ui/Button'
import { ConsoleChoice, ConsoleLink, ConsoleList, ConsoleScreen, ConsoleSection, ConsoleStepper, type Option } from '../ui/console'
import { CategoryScreen } from './CategoryScreen'
import { categorySummary, DIFFICULTY_OPTIONS, FORMAT_HINT, FORMAT_OPTIONS, fmtTime, TIME_OPTIONS, type Format, type InviteMethod } from './options'

const MATCH_OPTIONS: Option<number>[] = [{ value: 1, label: 'Single round' }, { value: 3, label: 'Best of 3' }, { value: 5, label: 'Best of 5' }]
const QUESTION_OPTIONS: Option<number>[] = [3, 5, 7, 10, 15].map((n) => ({ value: n, label: `${n} questions` }))

type Opponent = { kind: 'friend'; id: number } | { kind: 'new' }

/** New Game: who to play, then the rules. Friends you've played before come first. */
export function ChallengeNew() {
  const city = useCity()
  const nav = useNavigate()
  const { user } = useAuth()
  const [view, setView] = useState<'setup' | 'categories'>('setup')
  const [friends, setFriends] = useState<Friend[] | null>(null)
  const [opponent, setOpponent] = useState<Opponent | null>(null)
  const [format, setFormat] = useState<Format>('rounds')
  const [rounds, setRounds] = useState(3)
  const [perRound, setPerRound] = useState(5)
  const [seconds, setSeconds] = useState(120)
  const [topics, setTopics] = useState<string[]>([])
  const [difficulty, setDifficulty] = useState('mixed')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!user) return
    api<{ friends: Friend[] }>('/me/friends').then(({ friends }) => {
      setFriends(friends)
      setOpponent((o) => o ?? (friends[0] ? { kind: 'friend', id: friends[0].id } : { kind: 'new' }))
    }).catch(() => { setFriends([]); setOpponent({ kind: 'new' }) })
  }, [user])

  if (user === undefined) return <div className="screen center"><p className="dim">Loading…</p></div>
  if (!user) return <Navigate to={`/${city.slug}/signin?next=${encodeURIComponent(`/${city.slug}/challenge/new`)}`} replace />
  if (view === 'categories') return <CategoryScreen topics={city.topics} selected={topics} onChange={setTopics} onDone={() => setView('setup')} />

  const timed = format === 'timed'
  const picked = opponent?.kind === 'friend' ? friends?.find((f) => f.id === opponent.id) : undefined
  /** Creates the game, then (for someone new) sends the invite the way the player tapped. */
  const create = async (method?: InviteMethod) => {
    setBusy(true); setError('')
    try {
      const body = {
        format, rounds_total: rounds, topic_slugs: topics, difficulty, visitor: visitorInfo(),
        ...(timed ? { time_limit_seconds: seconds } : { questions_per_round: perRound }),
        ...(picked ? { friend_id: picked.id } : {}),
      }
      const c = await api<Challenge>(`/cities/${city.slug}/challenges`, body)
      const here = `/${city.slug}/c/${c.token}`
      if (method) {
        const link = inviteUrl(city.slug, c.token)
        const text = inviteText(user?.name ?? 'A friend', city.name)
        if (method === 'copy') await copyLink(link)
        else if (method === 'share') await shareLink(link, text)
        else window.location.href = method === 'text' ? smsLink(text, link) : mailLink(text, link)
      }
      nav(here, { state: method ? { invite: method, copied: method === 'copy' } : undefined })
    } catch (e) { setError(e instanceof ApiError ? e.message : 'Could not create the game.'); setBusy(false) }
  }

  return (
    <ConsoleScreen eyebrow={`Challenge · ${city.name}`} title="New game" onBack={() => nav(`/${city.slug}/challenge`)} error={error}
      primary={picked ? { label: busy ? 'Creating…' : `Challenge ${picked.name}`, onClick: () => create(), disabled: busy } : undefined}>
      <ConsoleSection title="Who are you playing?">
        <ConsoleList label="Opponent" autoFocus={false}>
          {(friends ?? []).map((f) => (
            <ConsoleChoice key={f.id} featured badge="Friend" selected={opponent?.kind === 'friend' && opponent.id === f.id}
              onSelect={() => setOpponent({ kind: 'friend', id: f.id })} hint={`Send ${f.name} a game. They'll get an email and it will be waiting in their games.`}>
              <span className="c-avatar" aria-hidden>{f.name.slice(0, 1).toUpperCase()}</span>
              <span>{f.name}<small>Play again</small></span>
            </ConsoleChoice>
          ))}
          <ConsoleChoice selected={opponent?.kind === 'new'} onSelect={() => setOpponent({ kind: 'new' })}
            hint="Invite someone new by text, share sheet, link or email (buttons at the bottom). They become a friend when they accept.">
            <span className="c-avatar plain" aria-hidden>+</span>
            <span>{friends && friends.length ? 'Someone new' : 'Invite a friend'}<small>Text, link or email</small></span>
          </ConsoleChoice>
        </ConsoleList>
      </ConsoleSection>

      <ConsoleSection title="Rules">
        <ConsoleList label="Game rules" autoFocus={false}>
          <ConsoleStepper label="Mode" hint={FORMAT_HINT} options={FORMAT_OPTIONS} value={format} onChange={setFormat} />
          <ConsoleStepper label="Match" hint={timed ? 'How many timed rounds. The first to win most of them takes the match.' : 'The first to win most of the rounds takes the match. A tie plays on.'} options={MATCH_OPTIONS} value={rounds} onChange={setRounds} />
          {timed
            ? <ConsoleStepper label="Time" hint="Each player gets this long per round. Most right answers wins; harder questions are worth a little extra." options={TIME_OPTIONS.map((o) => ({ ...o, label: fmtTime(o.value) }))} value={seconds} onChange={setSeconds} />
            : <ConsoleStepper label="Questions" hint="Questions per round. You both get the same ones." options={QUESTION_OPTIONS} value={perRound} onChange={setPerRound} />}
          <ConsoleLink label="Categories" value={categorySummary(city.topics, topics)} hint="Choose which topics to be asked about." onClick={() => setView('categories')} />
          <ConsoleStepper label="Difficulty" hint="Mixed starts easy and builds to a hard finish." options={DIFFICULTY_OPTIONS} value={difficulty} onChange={setDifficulty} />
        </ConsoleList>
      </ConsoleSection>

      {opponent?.kind === 'new' && (
        <ConsoleSection title="Create the game and send the invite">
          <div className="invite-actions">
            <Button onClick={() => create('text')} disabled={busy}>Text</Button>
            <Button variant="alt" onClick={() => create('share')} disabled={busy}>Share…</Button>
            <Button variant="alt" onClick={() => create('copy')} disabled={busy}>Copy link</Button>
            <Button variant="alt" onClick={() => create('email')} disabled={busy}>Email</Button>
          </div>
        </ConsoleSection>
      )}
    </ConsoleScreen>
  )
}