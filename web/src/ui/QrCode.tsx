import { useEffect, useState } from 'react'
import QRCode from 'qrcode'

/** QR code as inline SVG (dark modules on white for reliable phone scanning). */
export function QrCode({ value, size = 160 }: { value: string; size?: number }) {
  const [svg, setSvg] = useState('')
  useEffect(() => {
    let live = true
    QRCode.toString(value, { type: 'svg', margin: 1, errorCorrectionLevel: 'M' }).then((s) => { if (live) setSvg(s) })
    return () => { live = false }
  }, [value])
  return (
    <div
      className="qr"
      role="img"
      aria-label={`QR code that opens ${value}`}
      style={{ width: size, height: size }}
      dangerouslySetInnerHTML={{ __html: svg }}
    />
  )
}
