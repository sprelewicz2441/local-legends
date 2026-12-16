import { useCallback, useEffect, useState, type FormEvent } from 'react'
import { NavLink, Outlet } from 'react-router-dom'
import { ApiError } from '../lib/api'
import { AUTH_LOST, adminApi, clearToken, getToken, setToken } from './adminApi'
import type { AdminMeta } from './types'
import { Button } from '../ui/Button'

function Login({ onDone }: { onDone: () => void }) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const submit = async (e: FormEvent) => {
    e.preventDefault(); setError('')
    try {
      const r = await adminApi<{ token: string }>('/session', { email, password })
      setToken(r.token); onDone()
    } catch (err) { setError(err instanceof ApiError ? err.message : 'Could not sign in') }
  }
  return (
    <form className="screen" onSubmit={submit}>
      <div className="logo" style={{ marginTop: 40 }}>Admin<br /><span>Sign in</span></div>
      <div className="grow" />
      <input className="input" type="email" aria-label="Email" placeholder="Email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} />
      <input className="input" type="password" aria-label="Password" placeholder="Password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
      <p className="err" role="alert">{error}</p>
      <Button type="submit" disabled={!email || !password}>Sign in</Button>
    </form>
  )
}

/** Gate for /admin/*: shows the login form until the server accepts our token, then loads shared metadata. */
export function AdminLayout() {
  const [authed, setAuthed] = useState<boolean | null>(getToken() ? null : false)
  const [meta, setMeta] = useState<AdminMeta | null>(null)

  const check = useCallback(() => {
    if (!getToken()) { setAuthed(false); return }
    adminApi<AdminMeta>('/meta').then((m) => { setMeta(m); setAuthed(true) }).catch(() => setAuthed(false))
  }, [])
  useEffect(() => {
    check()
    window.addEventListener(AUTH_LOST, check)
    return () => window.removeEventListener(AUTH_LOST, check)
  }, [check])

  if (authed === null) return <div className="screen center"><p className="dim">Loading…</p></div>
  if (!authed || !meta) return <Login onDone={check} />
  return (
    <div className="admin">
      <header className="admin-nav">
        <b className="brand">Local Legends · Admin</b>
        <nav>
          <NavLink to="/admin/generate">Generate</NavLink>
          <NavLink to="/admin/review">Review</NavLink>
          <NavLink to="/admin/library">Library</NavLink>
          <NavLink to="/admin/metrics">Metrics</NavLink>
          <NavLink to="/admin/share">Share</NavLink>
        </nav>
        <button className="link" onClick={() => { clearToken(); setAuthed(false) }}>Sign out</button>
      </header>
      <main><Outlet context={{ meta }} /></main>
    </div>
  )
}
