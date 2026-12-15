import { Backdrop } from '../ui/Backdrop'
import { SoundToggle } from '../ui/SoundToggle'
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react'
import { Outlet, useParams } from 'react-router-dom'
import { api } from './api'
import { applyCityTheme, type CityTheme } from '../theme/applyCityTheme'
import type { TopicInfo } from './types'
import { usePageTitle } from './pageTitle'

export interface City { slug: string; name: string; theme: CityTheme; topics: TopicInfo[] }
const Ctx = createContext<City | null>(null)
export const useCity = () => {
  const c = useContext(Ctx)
  if (!c) throw new Error('useCity outside CityLayout')
  return c
}

export function CityProvider({ city, children }: { city: City; children: ReactNode }) {
  return <Ctx.Provider value={city}>{children}</Ctx.Provider>
}

function TitleSync({ name }: { name: string }) { usePageTitle(name); return null }

/** Loads the city named in the URL, applies its theme, and renders child routes. */
export function CityLayout() {
  const { citySlug = '' } = useParams()
  const [city, setCity] = useState<City | null>(null)
  const [missing, setMissing] = useState(false)

  useEffect(() => {
    setCity(null); setMissing(false)
    api<City>(`/cities/${citySlug}`)
      .then((c) => { applyCityTheme(c.theme); setCity(c) })
      .catch(() => setMissing(true))
  }, [citySlug])

  if (missing) return <div className="screen center"><h1>City not found</h1></div>
  if (!city) return <div className="screen center"><p className="dim">Loading…</p></div>
  return <CityProvider city={city}><TitleSync name={city.name} /><Backdrop /><SoundToggle /><Outlet /></CityProvider>
}
