import { Link } from 'react-router-dom'
import { useCity } from '../lib/city'
import { play } from '../lib/sfx'
import { ConsoleList } from '../ui/console'
import { PartyIcon, SoloIcon, VersusIcon } from '../ui/menuIcons'
import { AccountBar } from './AccountBar'

/** The front door: pick how you want to play. A console-style main menu (↑ ↓ to move, Enter to choose). */
export function ModeHome() {
  const city = useCity()
  const base = `/${city.slug}`
  const items = [
    { to: `${base}/party`, icon: <PartyIcon />, title: 'Party', text: 'Everyone in the room, one shared screen. Join with a code.' },
    { to: `${base}/solo`, icon: <SoloIcon />, title: 'Solo', text: 'Play on your own: a set of questions or against the clock.' },
    { to: `${base}/challenge`, icon: <VersusIcon />, title: 'Challenge', text: 'Head-to-head with a friend, whenever you each have a minute.' },
  ]
  return (
    <div className="screen console">
      <AccountBar />
      <div className="logo" style={{ marginTop: 8 }}>Local<br /><span>Legends</span></div>
      <div className="hud" style={{ justifyContent: 'center' }}>{city.name}</div>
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
