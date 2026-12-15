import { useEffect } from 'react'
import { useLocation } from 'react-router-dom'

const SECTION_TITLES: Record<string, (city: string) => string> = {
  '': (c) => `Local Legends: ${c} Trivia for People Who Live Here`,
  party: (c) => `${c} Trivia Party Game for Groups | Local Legends`,
  solo: (c) => `Solo ${c} Trivia: Beat Your Best Score | Local Legends`,
  challenge: (c) => `Challenge a Friend to ${c} Trivia | Local Legends`,
  'challenge/new': (c) => `New Challenge | ${c} | Local Legends`,
  signin: () => 'Sign in | Local Legends',
}

/** Tab title for a path inside a city, e.g. "/buffalo/solo". Mirrors what the server renders for crawlers. */
export function titleFor(pathname: string, cityName: string): string {
  const city = cityName.split(',')[0]
  const section = pathname.split('/').filter(Boolean).slice(1).join('/')
  if (section.startsWith('run/')) return `Playing | ${city} | Local Legends`
  if (section.startsWith('c/')) return `Challenge match | ${city} | Local Legends`
  if (section.startsWith('join/') || section.startsWith('play/')) return `${city} Trivia Party | Local Legends`
  if (section.startsWith('tv/')) return `${city} Trivia Party (big screen) | Local Legends`
  return (SECTION_TITLES[section] ?? SECTION_TITLES[''])(city)
}

/** Keeps document.title in step with the current screen as people move around the single-page app. */
export function usePageTitle(cityName: string) {
  const { pathname } = useLocation()
  useEffect(() => { document.title = titleFor(pathname, cityName) }, [pathname, cityName])
}
