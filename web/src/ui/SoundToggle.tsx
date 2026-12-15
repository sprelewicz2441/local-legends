import { useSyncExternalStore } from 'react'
import { setSoundEnabled, soundEnabled, subscribeSound } from '../lib/sfx'

/** A small mute button, fixed in the corner on every screen. */
export function SoundToggle() {
  const on = useSyncExternalStore(subscribeSound, soundEnabled)
  return (
    <button type="button" className="sound-toggle" aria-label={on ? 'Mute sound' : 'Turn sound on'} aria-pressed={on} onClick={() => setSoundEnabled(!on)}>
      <svg className="icon" width="20" height="20" viewBox="0 0 24 24" aria-hidden="true">
        <path d="M4 9v6h4l5 4V5L8 9H4z" />
        {on ? <path d="M16 8.5a5 5 0 0 1 0 7M18.5 6a8.5 8.5 0 0 1 0 12" /> : <path d="M17 9l5 6M22 9l-5 6" />}
      </svg>
    </button>
  )
}
