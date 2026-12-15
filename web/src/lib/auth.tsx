import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { api, userTokenKey } from './api'

export interface User { id: number; email: string; name: string }
interface AuthState {
  /** undefined while we check a saved token, null when signed out. */
  user: User | null | undefined
  signIn: (token: string, user: User) => void
  signOut: () => void
  rename: (name: string) => Promise<void>
}

const Ctx = createContext<AuthState | null>(null)
export const useAuth = () => {
  const c = useContext(Ctx)
  if (!c) throw new Error('useAuth outside AuthProvider')
  return c
}

const read = () => { try { return localStorage.getItem(userTokenKey) } catch { return null } }

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null | undefined>(read() ? undefined : null)

  useEffect(() => {
    if (!read()) return
    let live = true
    api<User>('/me').then((u) => { if (live) setUser(u) }).catch(() => {
      try { localStorage.removeItem(userTokenKey) } catch { /* ignore */ }
      if (live) setUser(null)
    })
    return () => { live = false }
  }, [])

  const signIn = useCallback((token: string, u: User) => {
    try { localStorage.setItem(userTokenKey, token) } catch { /* ignore */ }
    setUser(u)
  }, [])
  const signOut = useCallback(() => {
    try { localStorage.removeItem(userTokenKey) } catch { /* ignore */ }
    setUser(null)
  }, [])
  const rename = useCallback(async (name: string) => { setUser(await api<User>('/me', { name }, 'PATCH')) }, [])

  const value = useMemo(() => ({ user, signIn, signOut, rename }), [user, signIn, signOut, rename])
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>
}
