import { createContext, useCallback, useContext, useEffect, useRef, useState, type KeyboardEvent, type ReactNode } from 'react'
import { play } from '../lib/sfx'
import './console.css'

// A small kit for "console game" setup screens: a titled panel of option rows you step through with ‹ ›, a help line
// for the highlighted row, and A / B button prompts at the bottom. Works by touch, mouse and keyboard
// (↑ ↓ move, ← → change, Enter = A, Esc = B).

const HintCtx = createContext<(hint: string) => void>(() => undefined)
const ROW = '[data-console-row]'

export interface Prompt { label: string; onClick: () => void; disabled?: boolean }

export function ConsoleScreen({ eyebrow, title, onBack, backLabel = 'Back', primary, error, aside, children }: {
  eyebrow?: string; title: string; onBack?: () => void; backLabel?: string; primary?: Prompt; error?: string; aside?: ReactNode; children: ReactNode
}) {
  // The help line belongs to the screen it was set on; a different screen starts blank.
  const [hinted, setHinted] = useState({ title, text: '' })
  const hint = hinted.title === title ? hinted.text : ''
  const setHint = (text: string) => setHinted({ title, text })
  const goBack = onBack
  const press = primary && !primary.disabled ? primary.onClick : undefined

  useEffect(() => { play('swoosh') }, [title])

  const back = useCallback(() => { if (goBack) { play('back'); goBack() } }, [goBack])
  const go = useCallback(() => { if (press) { play('confirm'); press() } }, [press])
  useEffect(() => {
    const onKey = (e: globalThis.KeyboardEvent) => {
      if (e.key === 'Escape' && goBack) { e.preventDefault(); back(); return }
      if (e.key !== 'Enter' || !press) return
      const t = e.target as HTMLElement
      // Buttons and links handle Enter themselves; on a row, or in a text box, Enter means "A".
      if (t.closest('button, a') && !t.matches(ROW)) return
      if (t.matches(`${ROW}, input, body`)) { e.preventDefault(); go() }
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [back, go, goBack, press])

  return (
    <div className="screen console">
      <header className="c-head">
        {eyebrow && <span className="c-eyebrow">{eyebrow}</span>}
        <h1 className="c-title">{title}</h1>
        {aside && <div className="c-aside">{aside}</div>}
      </header>
      <HintCtx.Provider value={setHint}>
        <div className="c-body">{children}</div>
      </HintCtx.Provider>
      <p className="c-hint" aria-live="polite">{hint || ' '}</p>
      <p className="err" role="alert">{error}</p>
      <footer className="c-prompts">
        {goBack ? <button type="button" className="c-prompt back" onClick={back}><span className="c-glyph" aria-hidden>B</span>{backLabel}</button> : <span />}
        {primary && (
          <button type="button" className="c-prompt go" onClick={go} disabled={primary.disabled}>
            {primary.label}<span className="c-glyph" aria-hidden>A</span>
          </button>
        )}
      </footer>
    </div>
  )
}

/** A vertical stack of rows. ↑ ↓ move between them; the first gets focus on arrival. */
export function ConsoleList({ children, label, autoFocus = true }: { children: ReactNode; label?: string; autoFocus?: boolean }) {
  const ref = useRef<HTMLDivElement>(null)
  useEffect(() => {
    if (!autoFocus) return
    const first = ref.current?.querySelector<HTMLElement>(ROW)
    if (first && !first.matches('input')) first.focus({ preventScroll: true })
  }, [autoFocus])
  const move = (e: KeyboardEvent) => {
    if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return
    const rows = [...(ref.current?.querySelectorAll<HTMLElement>(ROW) ?? [])]
    const i = rows.findIndex((r) => r === document.activeElement || r.contains(document.activeElement))
    const next = rows[i + (e.key === 'ArrowDown' ? 1 : -1)]
    if (next) { e.preventDefault(); next.focus(); play('move') }
  }
  return <div className="c-list" role="group" aria-label={label} ref={ref} onKeyDown={move}>{children}</div>
}

export function ConsoleSection({ title, children }: { title: string; children: ReactNode }) {
  return <section className="c-section"><h2 className="c-section-title">{title}</h2>{children}</section>
}

function useFocusHint(hint?: string) {
  const setHint = useContext(HintCtx)
  return () => setHint(hint ?? '')
}

export interface Option<T> { value: T; label: string }

/** One setting. ‹ › (or ← →, or tapping the value) steps through the choices. */
export function ConsoleStepper<T extends string | number>({ label, hint, options, value, onChange }: {
  label: string; hint?: string; options: Option<T>[]; value: T; onChange: (v: T) => void
}) {
  const onFocus = useFocusHint(hint)
  const i = Math.max(0, options.findIndex((o) => o.value === value))
  const step = (d: number) => { play('select'); onChange(options[(i + d + options.length) % options.length].value) }
  const key = (e: KeyboardEvent) => {
    if (e.key === 'ArrowRight') { e.preventDefault(); step(1) }
    if (e.key === 'ArrowLeft') { e.preventDefault(); step(-1) }
  }
  return (
    <div className="c-row c-stepper" data-console-row tabIndex={0} role="group" aria-label={`${label}: ${options[i]?.label}`} onFocus={onFocus} onClick={onFocus} onKeyDown={key}>
      <span className="c-label">{label}</span>
      <span className="c-control">
        <button type="button" tabIndex={-1} className="c-arrow" aria-label={`Previous ${label}`} onClick={(e) => { e.stopPropagation(); onFocus(); step(-1) }}>‹</button>
        <button type="button" tabIndex={-1} className="c-value" aria-label={`${label}: ${options[i]?.label}. Next option`} onClick={() => step(1)}>{options[i]?.label}</button>
        <button type="button" tabIndex={-1} className="c-arrow" aria-label={`Next ${label}`} onClick={(e) => { e.stopPropagation(); onFocus(); step(1) }}>›</button>
      </span>
      {options.length <= 8 && (
        <span className="c-dots" aria-hidden>{options.map((o, n) => <i key={String(o.value)} className={n === i ? 'on' : ''} />)}</span>
      )}
    </div>
  )
}

/** A row that opens another screen (e.g. Categories). */
export function ConsoleLink({ label, value, hint, onClick }: { label: string; value: string; hint?: string; onClick: () => void }) {
  const onFocus = useFocusHint(hint)
  return (
    <button type="button" className="c-row c-link" data-console-row onFocus={onFocus} onClick={() => { onFocus(); play('confirm'); onClick() }}>
      <span className="c-label">{label}</span>
      <span className="c-control"><span className="c-value static">{value}</span><span className="c-arrow static" aria-hidden>›</span></span>
    </button>
  )
}

/** A text entry row. */
export function ConsoleText({ label, hint, value, onChange, placeholder, maxLength, type = 'text', autoComplete, upper, autoFocus }: {
  label: string; hint?: string; value: string; onChange: (v: string) => void; placeholder?: string; maxLength?: number
  type?: 'text' | 'email'; autoComplete?: string; upper?: boolean; autoFocus?: boolean
}) {
  const onFocus = useFocusHint(hint)
  return (
    <label className="c-row c-text">
      <span className="c-label">{label}</span>
      <input data-console-row autoFocus={autoFocus} aria-label={label} className={upper ? 'c-input upper' : 'c-input'} type={type} value={value} placeholder={placeholder}
        maxLength={maxLength} autoComplete={autoComplete ?? 'off'} autoCapitalize={upper ? 'characters' : undefined}
        onFocus={onFocus} onChange={(e) => onChange(upper ? e.target.value.toUpperCase() : e.target.value)} />
    </label>
  )
}

/** A plain pick-one row (used for choosing who to play). */
export function ConsoleChoice({ selected, onSelect, children, hint, featured, badge }: {
  selected: boolean; onSelect: () => void; children: ReactNode; hint?: string; featured?: boolean; badge?: string
}) {
  const onFocus = useFocusHint(hint)
  return (
    <button type="button" role="radio" aria-checked={selected} data-console-row onFocus={onFocus} onClick={() => { onFocus(); play('select'); onSelect() }}
      className={`c-row c-choice${selected ? ' on' : ''}${featured ? ' featured' : ''}`}>
      <span className="c-radio" aria-hidden>{selected ? '✓' : ''}</span>
      <span className="c-choice-body">{children}</span>
      {badge && <span className="c-badge">{badge}</span>}
    </button>
  )
}

/** A big square tile (categories). */
export function ConsoleTile({ on, onClick, children }: { on: boolean; onClick: () => void; children: ReactNode }) {
  return (
    <button type="button" className={`c-tile${on ? ' on' : ''}`} aria-pressed={on} onClick={() => { play('select'); onClick() }}>
      <span className="c-check" aria-hidden>{on ? '✓' : ''}</span>{children}
    </button>
  )
}

/** A small action button in a console screen's body (e.g. Select All). */
export function ConsoleAction({ onClick, children, disabled }: { onClick: () => void; children: ReactNode; disabled?: boolean }) {
  return <button type="button" className="c-action" onClick={() => { play('confirm'); onClick() }} disabled={disabled}>{children}</button>
}
