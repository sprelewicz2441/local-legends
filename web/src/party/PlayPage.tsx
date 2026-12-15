import { useEffect } from 'react'
import { Navigate, useNavigate, useParams } from 'react-router-dom'
import { clearSession, loadSession } from '../lib/session'
import { useRoom } from '../lib/useRoom'
import { FinalScreen, IntroScreen, LobbyScreen, QuestionScreen, RevealScreen } from './screens'

export function PlayPage() {
  const { citySlug = '', code = '' } = useParams()
  const session = loadSession(code)
  if (!session) return <Navigate to={`/${citySlug}/join/${code}`} replace />
  return <Player code={code.toUpperCase()} token={session.token} citySlug={citySlug} />
}

function Player({ code, token, citySlug }: { code: string; token: string; citySlug: string }) {
  const { view, connected, rejected, error, offset, send } = useRoom(code, token)
  const nav = useNavigate()

  useEffect(() => {
    if (rejected) { clearSession(code); nav(`/${citySlug}/join/${code}`, { replace: true }) }
  }, [rejected, code, citySlug, nav])

  if (!view) return <div className="screen center"><p className="dim">Connecting…</p></div>

  return (
    <>
      {!connected && <div role="status" style={{ position: 'fixed', top: 0, left: 0, right: 0, background: 'var(--bad)', textAlign: 'center', padding: 6, zIndex: 10 }}>Reconnecting…</div>}
      {view.phase === 'lobby' && <LobbyScreen view={view} error={error} onStart={() => send('start')} />}
      {view.phase === 'intro' && <IntroScreen view={view} />}
      {view.phase === 'question' && <QuestionScreen key={view.index} view={view} offset={offset} onAnswer={(choice) => send('answer', { choice })} />}
      {view.phase === 'reveal' && <RevealScreen view={view} offset={offset} />}
      {view.phase === 'final' && <FinalScreen view={view} error={error} onRematch={() => send('rematch')} onHome={() => nav(`/${citySlug}`)} />}
    </>
  )
}
