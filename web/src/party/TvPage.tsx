import { useEffect } from 'react'
import { useParams } from 'react-router-dom'
import { useRoom } from '../lib/useRoom'
import { TvFinal, TvIntro, TvLobby, TvQuestion, TvReveal } from './tvScreens'


/** Shared-screen view for a TV or laptop. No login: it only ever receives the display view. */
export function TvPage() {
  const code = (useParams().code ?? '').toUpperCase()
  const { view, rejected, offset } = useRoom(code)
  // Lets the stylesheet quiet the backdrop while questions are on the big screen.
  useEffect(() => { document.body.classList.add('is-tv'); return () => document.body.classList.remove('is-tv') }, [])
  if (rejected) return <div className="screen center"><h1>Room not found</h1></div>
  if (!view) return <div className="screen center"><p className="dim">Connecting…</p></div>
  return (
    <>
      {view.phase === 'lobby' && <TvLobby view={view} />}
      {view.phase === 'intro' && <TvIntro view={view} />}
      {view.phase === 'question' && <TvQuestion key={view.index} view={view} offset={offset} />}
      {view.phase === 'reveal' && <TvReveal view={view} offset={offset} />}
      {view.phase === 'final' && <TvFinal view={view} />}
    </>
  )
}
