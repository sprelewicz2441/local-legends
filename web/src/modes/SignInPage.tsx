import { useCallback, useEffect, useRef, useState, type FormEvent } from 'react'
import { Link, useNavigate, useSearchParams } from 'react-router-dom'
import { api, ApiError } from '../lib/api'
import { useAuth, type User } from '../lib/auth'
import { useCity } from '../lib/city'
import { Button } from '../ui/Button'

/** Email sign-in: we email a 6-digit code (and a link that fills it in). No passwords. */
export function SignInPage() {
  const city = useCity()
  const nav = useNavigate()
  const { signIn } = useAuth()
  const [params] = useSearchParams()
  const next = params.get('next')?.startsWith('/') ? params.get('next')! : `/${city.slug}`
  const [email, setEmail] = useState(params.get('email') ?? '')
  const [name, setName] = useState('')
  const [code, setCode] = useState(params.get('code') ?? '')
  const [sent, setSent] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const auto = useRef(false)

  const verify = useCallback(async (e: string, c: string, n: string) => {
    setBusy(true); setError('')
    try {
      const r = await api<{ token: string; user: User }>('/auth/verify', { email: e, code: c, name: n || undefined })
      signIn(r.token, r.user)
      nav(next, { replace: true })
    } catch (err) { setError(err instanceof ApiError ? err.message : 'Could not sign in') } finally { setBusy(false) }
  }, [nav, next, signIn])

  // Arrived from the emailed link: sign in right away.
  useEffect(() => {
    const e = params.get('email'); const c = params.get('code')
    if (e && c && !auto.current) { auto.current = true; setSent(true); void verify(e, c, '') }
  }, [params, verify])

  const request = async (ev: FormEvent) => {
    ev.preventDefault(); setBusy(true); setError('')
    try { await api('/auth/code', { email, city_slug: city.slug }); setSent(true) } catch (err) { setError(err instanceof ApiError ? err.message : 'Could not send the code') } finally { setBusy(false) }
  }

  if (!sent) {
    return (
      <form className="screen" onSubmit={request}>
        <div className="logo" style={{ marginTop: 24 }}>Sign<br /><span>in</span></div>
        <p className="dim" style={{ textAlign: 'center' }}>We'll email you a code. No password needed.</p>
        <div className="grow" />
        <input className="input" type="email" aria-label="Email" placeholder="Email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />
        <input className="input" aria-label="Display name (new accounts)" placeholder="Display name (first time only)" maxLength={16} autoComplete="nickname" value={name} onChange={(e) => setName(e.target.value)} />
        <p className="err" role="alert">{error}</p>
        <Button type="submit" disabled={busy || !email.includes('@')}>Email me a code</Button>
        <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>Back</Link>
      </form>
    )
  }
  return (
    <form className="screen" onSubmit={(e) => { e.preventDefault(); void verify(email, code, name) }}>
      <div className="logo" style={{ marginTop: 24 }}>Check<br /><span>your email</span></div>
      <p className="dim" style={{ textAlign: 'center' }}>We sent a 6-digit code to <b>{email}</b>. It works for 10 minutes.</p>
      <div className="grow" />
      <input className="input code" aria-label="Sign-in code" placeholder="000000" inputMode="numeric" autoComplete="one-time-code" maxLength={6}
        value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))} />
      <p className="err" role="alert">{error}</p>
      <Button type="submit" disabled={busy || code.length < 6}>Sign in</Button>
      <Button type="button" variant="alt" onClick={() => { setSent(false); setCode(''); setError('') }}>Use a different email</Button>
    </form>
  )
}
