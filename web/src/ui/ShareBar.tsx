import { useState } from 'react'
import { shareMessage, type ShareMessage } from '../lib/share'
import { saveCard, type CardSpec } from '../lib/shareCard'
import { Button } from './Button'

/** "Share" (text + link) and "Save image" (the result card). Used on every results screen. */
export function ShareBar({ message, card, label = 'Share your result' }: { message: ShareMessage; card?: CardSpec; label?: string }) {
  const [note, setNote] = useState('')
  const share = async () => {
    const r = await shareMessage(message)
    if (r === 'copied') setNote('Copied. Paste it in a text, a group chat or a post.')
    else if (r === 'failed') setNote('')
  }
  const save = async () => {
    const r = await saveCard(card!)
    setNote(r === 'saved' ? 'Card saved to your downloads.' : r === 'failed' ? '' : '')
  }
  return (
    <div className="card stack share-bar" style={{ textAlign: 'center' }}>
      <Button onClick={share}>{label}</Button>
      {card && <button className="link" onClick={save}>Save as image</button>}
      {note && <p className="dim small" role="status">{note}</p>}
    </div>
  )
}
