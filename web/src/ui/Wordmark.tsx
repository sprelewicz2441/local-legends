/** The game's crest: a lozenge with a four-point star, drawn in the theme's gold. */
export function Crest({ size = 56 }: { size?: number }) {
  return (
    <svg className="crest" width={size} height={size} viewBox="0 0 64 64" aria-hidden>
      <defs>
        <linearGradient id="crest-gold" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#fff1b8" /><stop offset=".5" stopColor="var(--c-highlight)" /><stop offset="1" stopColor="#b9821c" />
        </linearGradient>
      </defs>
      <path d="M32 3 61 32 32 61 3 32Z" fill="none" stroke="url(#crest-gold)" strokeWidth="2.2" />
      <path d="M32 10 54 32 32 54 10 32Z" fill="color-mix(in srgb, var(--c-primary) 35%, #060a1a)" stroke="url(#crest-gold)" strokeWidth="1" />
      <path d="M32 15 36.2 27.8 49 32 36.2 36.2 32 49 27.8 36.2 15 32 27.8 27.8Z" fill="url(#crest-gold)" />
      <circle cx="32" cy="32" r="2.6" fill="#060a1a" />
      <circle cx="32" cy="3" r="1.8" fill="url(#crest-gold)" /><circle cx="32" cy="61" r="1.8" fill="url(#crest-gold)" />
      <circle cx="3" cy="32" r="1.8" fill="url(#crest-gold)" /><circle cx="61" cy="32" r="1.8" fill="url(#crest-gold)" />
    </svg>
  )
}

/** A thin ornamental rule with a diamond in the middle. */
export function Flourish() {
  return (
    <svg className="flourish" viewBox="0 0 240 14" aria-hidden>
      <path d="M0 7H98M142 7H240" stroke="url(#crest-gold)" strokeWidth="1" />
      <path d="M120 1 127 7 120 13 113 7Z" fill="url(#crest-gold)" />
      <path d="M104 7 108 4 112 7 108 10ZM128 7 132 4 136 7 132 10Z" fill="none" stroke="url(#crest-gold)" strokeWidth=".8" />
    </svg>
  )
}

/** Title-screen lockup for the front door. */
export function Wordmark({ city }: { city: string }) {
  return (
    <header className="wordmark">
      <Crest />
      <div className="logo">Local<br /><span>Legends</span></div>
      <Flourish />
      <div className="hud">{city}</div>
    </header>
  )
}
