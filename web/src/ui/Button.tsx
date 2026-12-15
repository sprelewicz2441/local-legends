import type { ButtonHTMLAttributes } from 'react'
import { play } from '../lib/sfx'

/** The standard button. Makes the confirm sound when pressed. */
export function Button({ variant = 'primary', className = '', onClick, ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: 'primary' | 'alt' | 'hot' }) {
  return <button {...p} onClick={onClick && ((e) => { play('confirm'); onClick(e) })} className={`btn ${variant} ${className}`} />
}
