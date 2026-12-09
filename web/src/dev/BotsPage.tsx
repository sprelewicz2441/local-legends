import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { api } from '../lib/api'
import { saveSession } from '../lib/session'
import type { RoomSession } from '../lib/types'
import { Button } from '../ui/Button'

/** Dev-only: spins up a party room, fills it with bots, and lets you join as the human host. */
export function BotsPage() {
  const nav = useNavigate()
  const [bots, setBots] = useState(5)
  const [count, setCount] = useState(5)
  const [fast, setFast] = useState(false)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [room, setRoom] = useState<RoomSession | null>(null)

  const create = async () => {
    setBusy(true); setError('')
    try {
      const timing = fast ? { intro_ms: 1500, question_ms: 5000, reveal_ms: 3000 } : undefined
      const s = await api<RoomSession>('/cities/buffalo/rooms', { name: 'You', settings: { count }, timing })
      await api(`/cities/buffalo/rooms/${s.code}/bots`, { count: bots })
      saveSession(s)
      setRoom(s)
    } catch (e) { setError((e as Error).message) } finally { setBusy(false) }
  }

  return (
    <div className="screen">
      <h1>Dev · Bot room</h1>
      <p className="dim">Creates a Buffalo room with bots who answer on their own. You are the host. Dev builds only.</p>
      <label className="stack">Bots: {bots}<input type="range" min={1} max={20} value={bots} onChange={(e) => setBots(+e.target.value)} /></label>
      <label className="stack">Questions: {count}<input type="range" min={1} max={20} value={count} onChange={(e) => setCount(+e.target.value)} /></label>
      <label><input type="checkbox" checked={fast} onChange={(e) => setFast(e.target.checked)} /> Fast timers (5s questions)</label>
      <p className="err" role="alert">{error}</p>
      {!room ? <Button onClick={create} disabled={busy}>Create room with bots</Button> : (
        <div className="stack">
          <div className="code-big">{room.code}</div>
          <Button onClick={() => nav(`/buffalo/play/${room.code}`)}>Play as host</Button>
          <Button variant="alt" onClick={() => window.open(`/buffalo/tv/${room.code}`, '_blank')}>Open shared screen ↗</Button>
        </div>
      )}
    </div>
  )
}
