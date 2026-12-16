import { Link, useSearchParams } from 'react-router-dom'
import { useCity } from '../lib/city'

const num = (v: string | null, max = 1_000_000) => { const n = Number.parseInt(v ?? '', 10); return Number.isFinite(n) ? Math.min(Math.max(n, 0), max) : null }

/** Where a shared result link lands: what was shared, and one big button to play. Reads only numbers from the link. */
export function ShareLanding() {
  const city = useCity()
  const [q] = useSearchParams()
  const place = city.name.split(',')[0]
  const kind = q.get('k')
  const score = num(q.get('s')), correct = num(q.get('c'), 1000), total = num(q.get('t'), 1000)
  const rank = num(q.get('r'), 30), players = num(q.get('p'), 30)
  const mine = num(q.get('w'), 9), theirs = num(q.get('l'), 9)

  let eyebrow = `${place} trivia`, big = '', line = '', cta = { to: `/${city.slug}`, label: `Play ${place} trivia` }, sub = `How well do you know ${place}?`
  const number = num(q.get('n'), 100_000)
  if (kind === 'daily' && score != null && number) {
    eyebrow = `Daily #${number}`; big = score.toLocaleString('en-US')
    line = correct != null && total != null ? `${correct} of ${total} right` : ''
    cta = { to: `/${city.slug}/daily`, label: 'Play today’s daily' }; sub = `Everyone in ${place} gets the same five questions each day. One try.`
  } else if (kind === 'solo' && score != null) {
    eyebrow = 'Their score'; big = score.toLocaleString('en-US')
    line = correct != null && total != null ? `${correct} of ${total} right` : ''
    cta = { to: `/${city.slug}/solo`, label: 'Beat it' }; sub = 'Pick your topics, race the clock, and see if you can top that.'
  } else if (kind === 'party' && rank != null && players != null) {
    eyebrow = rank === 1 ? 'Party winner' : 'Party result'; big = rank === 1 ? '1st' : `#${rank}`
    line = `of ${players} players`
    cta = { to: `/${city.slug}/party`, label: 'Host your own party' }; sub = 'Questions on the big screen, answers on everyone’s phone.'
  } else if (kind === 'win' && mine != null && theirs != null) {
    eyebrow = 'Match won'; big = `${mine}–${theirs}`; line = 'head-to-head'
    cta = { to: `/${city.slug}/challenge/new`, label: 'Challenge a friend' }; sub = 'Play on your own time. Best of 1, 3 or 5 rounds.'
  }

  return (
    <div className="screen center">
      <div className="hud" style={{ justifyContent: 'center' }}>{eyebrow}</div>
      {big && <div className="intro-title">{big}</div>}
      {line && <p style={{ textAlign: 'center' }}>{line}</p>}
      <p className="dim" style={{ textAlign: 'center' }}>{sub}</p>
      <div className="grow" />
      <Link className="btn primary" style={{ textAlign: 'center', textDecoration: 'none', alignSelf: 'stretch' }} to={cta.to}>{cta.label}</Link>
      <Link className="dim" style={{ textAlign: 'center' }} to={`/${city.slug}`}>See all game modes</Link>
    </div>
  )
}
