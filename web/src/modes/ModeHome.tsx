import { Link } from 'react-router-dom'
import { useCity } from '../lib/city'
import { play } from '../lib/sfx'
import { ConsoleList } from '../ui/console'
import { loadDaily, localStreak } from '../lib/daily'
import { DailyIcon, PartyIcon, SoloIcon, VersusIcon } from '../ui/menuIcons'
import { Wordmark } from '../ui/Wordmark'
import { AccountBar } from './AccountBar'
import { useDaily } from '../lib/useDaily'

/** One line for the Daily menu row: what's waiting, or that today's is done. */
function dailyText(city: string, info: ReturnType<typeof useDaily>): string {
  const base = 'Five questions, the same for everyone, once a day.'
  if (!info) return base
  if (info.run?.phase === 'finished' || loadDaily(city, info.date)?.done) return 'Done for today. A new one arrives at midnight.'
  if (info.run || loadDaily(city, info.date)) return 'Pick up where you left off.'
  const streak = info.streak ?? localStreak(city, info.date)
  return streak > 0 ? `${base} 🔥 ${streak} day streak.` : base
}

/** The front door: pick how you want to play. A console-style main menu (↑ ↓ to move, Enter to choose). */
export function ModeHome() {
  const city = useCity()
  const base = `/${city.slug}`
  const daily = useDaily(city.slug)
  const items = [
    { to: `${base}/daily`, icon: <DailyIcon />, title: 'Daily', text: dailyText(city.slug, daily) },
    { to: `${base}/party`, icon: <PartyIcon />, title: 'Party', text: 'Everyone in the room, one shared screen. Join with a code.' },
    { to: `${base}/solo`, icon: <SoloIcon />, title: 'Solo', text: 'Play on your own: a set of questions or against the clock.' },
    { to: `${base}/challenge`, icon: <VersusIcon />, title: 'Challenge', text: 'Head-to-head with a friend, whenever you each have a minute.' },
  ]
  return (
    <div className="screen console">
      <AccountBar />
      <Wordmark city={city.name} />
      <div className="grow" />
      <nav aria-label="Game modes">
        <ConsoleList label="Game modes">
          {items.map((m) => (
            <Link key={m.to} className="c-row c-menu-item" data-console-row to={m.to} onClick={() => play('confirm')}>
              <span className="c-menu-icon">{m.icon}</span>
              <span className="c-menu-text"><b>{m.title}</b><span>{m.text}</span></span>
              <span className="c-menu-go" aria-hidden>›</span>
            </Link>
          ))}
        </ConsoleList>
      </nav>
      <div className="grow" />
    </div>
  )
}
