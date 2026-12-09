import { useEffect, useState } from 'react'
import { applyCityTheme, type CityTheme } from './theme/applyCityTheme'

interface City { slug: string; name: string; theme: CityTheme }

export default function App() {
  const [city, setCity] = useState<City | null>(null)

  useEffect(() => {
    fetch('/api/v1/cities/buffalo')
      .then((r) => r.json())
      .then((c: City) => { applyCityTheme(c.theme); setCity(c) })
      .catch(() => setCity(null))
  }, [])

  return (
    <main style={{ display: 'grid', placeItems: 'center', minHeight: '100dvh', textAlign: 'center' }}>
      <div>
        <h1 style={{ fontSize: 36 }}>Local <span style={{ color: 'var(--c-highlight)' }}>Legends</span></h1>
        <p style={{ color: 'var(--text-dim)' }}>{city ? city.name : 'Connecting…'}</p>
      </div>
    </main>
  )
}
