import { Link } from 'react-router-dom'
import { useCity } from '../lib/city'
import { AccountBar } from './AccountBar'

/** The front door: pick how you want to play. */
export function ModeHome() {
  const city = useCity()
  const base = `/${city.slug}`
  return (
    <div className="screen">
      <AccountBar />
      <div className="logo" style={{ marginTop: 8 }}>Local<br /><span>Legends</span></div>
      <div className="hud" style={{ justifyContent: 'center' }}>{city.name}</div>
      <div className="grow" />
      <nav className="modes" aria-label="Game modes">
        <Link className="mode card" to={`${base}/party`}>
          <b>Party</b><span>Everyone in the room, one shared screen. Join with a code.</span>
        </Link>
        <Link className="mode card" to={`${base}/solo`}>
          <b>Solo</b><span>Play on your own and beat your best score.</span>
        </Link>
        <Link className="mode card" to={`${base}/challenge`}>
          <b>Challenge a friend</b><span>Head-to-head, a few rounds, play whenever you like.</span>
        </Link>
      </nav>
      <div className="grow" />
    </div>
  )
}
