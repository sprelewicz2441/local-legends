import type { ReactNode } from 'react'

export function Chip({ on, onClick, children }: { on?: boolean; onClick?: () => void; children: ReactNode }) {
  const cls = `chip${on ? ' on' : ''}`
  return onClick
    ? <button type="button" className={cls} aria-pressed={!!on} onClick={onClick}>{children}</button>
    : <span className={cls}>{children}</span>
}
