import type { ButtonHTMLAttributes } from 'react'

export function Button({ variant = 'primary', className = '', ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: 'primary' | 'alt' | 'hot' }) {
  return <button {...p} className={`btn ${variant} ${className}`} />
}
