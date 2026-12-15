import { useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { useAuth } from '../lib/auth'
import { useCity } from '../lib/city'

/** Small header: who you are and a way to sign in or out. Hidden on party screens, which need no account. */
export function AccountBar() {
  const { user, signOut, rename } = useAuth()
  const city = useCity()
  const loc = useLocation()
  const [editing, setEditing] = useState(false)
  const [name, setName] = useState('')
  const [error, setError] = useState('')

  if (user === undefined) return <div className="acct" />
  if (!user) {
    return <div className="acct"><Link to={`/${city.slug}/signin?next=${encodeURIComponent(loc.pathname)}`}>Sign in</Link></div>
  }
  const save = async () => {
    try { await rename(name); setEditing(false); setError('') } catch (e) { setError((e as Error).message) }
  }
  return (
    <div className="acct">
      {editing ? (
        <span className="acct-edit">
          <input className="input" aria-label="Display name" maxLength={16} value={name} onChange={(e) => setName(e.target.value)} />
          <button className="link" onClick={save}>Save</button> <button className="link" onClick={() => setEditing(false)}>Cancel</button>
          {error && <span className="err" role="alert">{error}</span>}
        </span>
      ) : (
        <>
          <button className="link" onClick={() => { setName(user.name); setEditing(true) }} aria-label="Change display name">{user.name}</button>
          <Link to={`/${city.slug}/challenge`}>My games</Link>
          <button className="link" onClick={signOut}>Sign out</button>
        </>
      )}
    </div>
  )
}
