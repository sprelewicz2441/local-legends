import { useEffect, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { dailyCard, dailyShare, inviteText, inviteUrl, joinUrl, partyCard, partyShare, soloCard, soloShare, winCard, winShare, type ShareMessage } from '../lib/share'
import { drawCard, saveCard, type CardSpec } from '../lib/shareCard'
import type { RunSummary } from '../lib/types'
import type { AdminMeta } from './types'

const answers = (pattern: string): RunSummary['answers'] =>
  pattern.split('').map((c, i) => ({ prompt: `Q${i + 1}`, correct_answer: 'A', choice: c === 'y' ? 'A' : 'B', correct: c === 'y', points: c === 'y' ? 100 : 0 }))
const solo = (pattern: string, score: number, extra: Partial<RunSummary> = {}): RunSummary =>
  ({ score, correct_count: pattern.split('').filter((c) => c === 'y').length, total: pattern.length, total_ms: 0, answers: answers(pattern), ...extra })

interface Preview { title: string; description: string; image: string }

/** What the server really serves for a link: the title and description a text message or feed would show. */
function useLinkPreview(url: string | null): Preview | null | undefined {
  const [preview, setPreview] = useState<Preview | null | undefined>(undefined)
  useEffect(() => {
    if (!url) return
    let live = true
    fetch(url).then((r) => r.text()).then((html) => {
      if (!live) return
      const doc = new DOMParser().parseFromString(html, 'text/html')
      const meta = (p: string) => doc.querySelector(`meta[property="${p}"]`)?.getAttribute('content') ?? ''
      const title = meta('og:title')
      setPreview(title ? { title, description: meta('og:description'), image: meta('og:image') } : null)
    }).catch(() => { if (live) setPreview(null) })
    return () => { live = false }
  }, [url])
  return url ? preview : null
}

function Unfurl({ url }: { url: string }) {
  const p = useLinkPreview(url)
  if (p === undefined) return <p className="dim small">Loading the link preview…</p>
  if (p === null) return <p className="dim small">The link preview is only served by the live site (not the local dev server).</p>
  return (
    <div className="unfurl">
      {p.image && <img src={p.image} alt="" />}
      <div><b>{p.title}</b><p className="dim small">{p.description}</p><p className="dim small">locallegends.fun</p></div>
    </div>
  )
}

function CardImage({ spec }: { spec: CardSpec }) {
  const [src, setSrc] = useState<string | null | undefined>(undefined)
  useEffect(() => {
    let live = true
    drawCard(spec).then((c) => { if (live) setSrc(c ? c.toDataURL('image/png') : null) })
    return () => { live = false }
  }, [spec])
  if (src === undefined) return <div className="dim small">Drawing…</div>
  if (src === null) return <div className="dim small">Image unavailable in this browser.</div>
  return <img className="share-card-img" src={src} alt={`${spec.eyebrow}: ${spec.big}`} />
}

function Sample({ title, when, message, card, image, preview = true }: { title: string; when: string; message: ShareMessage; card?: CardSpec; image?: string; preview?: boolean }) {
  const [copied, setCopied] = useState(false)
  const copy = async () => { try { await navigator.clipboard.writeText(`${message.text}\n${message.url}`); setCopied(true); setTimeout(() => setCopied(false), 1500) } catch { /* ignore */ } }
  return (
    <section className="card stack share-sample">
      <div><h3>{title}</h3><p className="dim small">{when}</p></div>
      <div className="share-grid">
        <div className="stack">
          <h4>Share text</h4>
          <pre className="share-text">{message.text}</pre>
          <p className="small"><a href={message.url} target="_blank" rel="noreferrer">{message.url}</a></p>
          <div className="row"><button className="link" onClick={copy}>{copied ? 'Copied' : 'Copy text and link'}</button></div>
          <h4>Link preview</h4>
          {preview ? <Unfurl url={message.url} /> : <p className="dim small">Built from the challenger’s real name when someone opens a real invite link.</p>}
        </div>
        {image && (
          <div className="stack">
            <h4>Link preview picture</h4>
            <img className="share-card-img" src={image} alt="The picture invite links show in a text or feed" />
            <p className="dim small">Every invite link shows this picture.</p>
          </div>
        )}
        {card && (
          <div className="stack">
            <h4>Image card</h4>
            <CardImage spec={card} />
            <div className="row"><button className="link" onClick={() => saveCard(card, 'local-legends-card.png')}>Download PNG</button></div>
          </div>
        )}
      </div>
    </section>
  )
}

const TAGS: [string, string][] = [
  ['share-solo', 'Someone opened a shared Solo result'],
  ['share-party', 'Someone opened a shared Party result'],
  ['share-win', 'Someone opened a shared match win'],
  ['share-daily', 'Someone opened a shared Daily result'],
  ['invite', 'Someone opened a Challenge invite link'],
  ['party-join', 'Someone joined a Party by QR code or link'],
]

/** Every share message, image card and link preview the game can produce, with sample data. */
export function SharePage() {
  const { meta } = useOutletContext<{ meta: AdminMeta }>()
  const city = meta.cities[0] ?? { slug: 'buffalo', name: 'Buffalo, NY' }
  const strong = solo('yyynyyyyyy', 1240)
  const rough = solo('nynnynnnyn', 380)
  const timed = solo('yyyyyyyynyyyyyyynyyyy', 1730, { timed: true, time_limit_s: 120 })
  return (
    <div className="stack share-page">
      <h1>Share cards</h1>
      <p className="dim">Everything people can share, built from sample data with the same code the game uses. The link previews are fetched from the live server, so what you see is what a text message or feed gets.</p>

      <h2>Solo</h2>
      <Sample title="Solo: strong game" when="Results screen after a classic Solo game." message={soloShare(city, strong)} card={soloCard(city, strong)} />
      <Sample title="Solo: rough game" when="Same screen, a low score. People can still share it." message={soloShare(city, rough)} card={soloCard(city, rough)} />
      <Sample title="Solo: timed run" when="Results screen after a timed Solo run." message={soloShare(city, timed)} card={soloCard(city, timed)} />

      <h2>Daily</h2>
      <Sample title="Daily result" when="Results screen after today's daily. The streak flame appears from 2 days." message={dailyShare(city, 12, solo('yynyy', 1060), 3)} card={dailyCard(city, 12, solo('yynyy', 1060))} />

      <h2>Party</h2>
      <Sample title="Party: winner" when="Final screen, for the player who came 1st." message={partyShare(city, 1, 8, 1240)} card={partyCard(city, 1, 8, 1240)} />
      <Sample title="Party: other places" when="Final screen, for everyone else (shown here for 3rd of 8)." message={partyShare(city, 3, 8, 900)} card={partyCard(city, 3, 8, 900)} />

      <h2>Challenge</h2>
      <Sample title="Match win" when="Match page after you win. Losers get a Rematch button instead." message={winShare(city, { your_wins: 2, their_wins: 1 }, 'Maya')} card={winCard(city, { your_wins: 2, their_wins: 1 }, 'Maya')} />
      <Sample title="Invite" when="Sent by text, share sheet, copy or email when you challenge a friend. Also the way to invite someone to a non-Party match."
        message={{ text: inviteText('Sam', city.name), url: inviteUrl(city.slug, 'SAMPLE') }} image="/og-invite.jpg" preview={false} />
      <Sample title="Party join link" when="Inside the QR code on the lobby and TV screens."
        message={{ text: 'Scan to join the room.', url: joinUrl(city.slug, 'ABCD') }} preview={false} />

      <h2>Link tags</h2>
      <p className="dim">Each link carries a <code>ref</code> tag. They show up as the visitor’s source on the Metrics page, so you can see which kind of share brings people in.</p>
      <table className="share-tags"><tbody>{TAGS.map(([t, d]) => <tr key={t}><td><code>{t}</code></td><td>{d}</td></tr>)}</tbody></table>
    </div>
  )
}
