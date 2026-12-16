import { useEffect, useState } from 'react'
import { api } from './api'
import type { DailyInfo } from './types'

/** Today's daily info, plus where this device is with it. `undefined` while loading, `null` if the server can't be reached. */
export function useDaily(city: string): DailyInfo | null | undefined {
  const [info, setInfo] = useState<DailyInfo | null | undefined>(undefined)
  useEffect(() => {
    let live = true
    api<DailyInfo>(`/cities/${city}/daily`).then((d) => { if (live) setInfo(d) }).catch(() => { if (live) setInfo(null) })
    return () => { live = false }
  }, [city])
  return info
}

