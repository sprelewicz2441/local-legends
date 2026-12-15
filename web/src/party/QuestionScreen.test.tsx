import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it, vi } from 'vitest'
import { CityProvider } from '../lib/city'
import type { View } from '../lib/types'
import { Awards, FinalScreen, QuestionScreen } from './screens'
import { ScorePop } from '../ui/ScorePop'
import { Leaderboard } from '../ui/Leaderboard'

const view = (over: Partial<View> = {}): View => ({
  role: 'player', code: 'ABCD', city_slug: 'buffalo', phase: 'question', server_now: Date.now(),
  settings: { count: 10, topics: [], difficulty: 'mixed' }, timing: { intro_ms: 3000, question_ms: 10000, reveal_ms: 6000 },
  host_id: 'h', me: { id: 'p', name: 'Dev', score: 0, rank: 1 }, index: 0, total: 10, prompt: 'Which?',
  options: ['Alpha', 'Bravo', 'Charlie', 'Delta'], deadline_at: Date.now() + 10_000, answered_count: 0, player_count: 3, locked: null,
  ...over,
})
const city = { slug: 'buffalo', name: 'Buffalo', theme: { primary: '#000000', accent: '#000000', deep: '#000000', highlight: '#000000' }, topics: [] }
const renderQ = (v: View, onAnswer = vi.fn()) =>
  render(<CityProvider city={city}><QuestionScreen view={v} offset={0} onAnswer={onAnswer} /></CityProvider>)

describe('QuestionScreen', () => {
  it('sends the tapped option once and locks the rest', async () => {
    const onAnswer = vi.fn()
    renderQ(view(), onAnswer)
    await userEvent.click(screen.getByRole('button', { name: /Bravo/ }))
    await userEvent.click(screen.getByRole('button', { name: /Charlie/ }))
    expect(onAnswer).toHaveBeenCalledTimes(1)
    expect(onAnswer).toHaveBeenCalledWith('Bravo')
    expect(screen.getByRole('button', { name: /Bravo/ })).toHaveClass('lock')
    expect(screen.getByRole('button', { name: /Charlie/ })).toBeDisabled()
  })
  it('restores a locked answer after a reconnect', () => {
    renderQ(view({ locked: 'Delta' }))
    expect(screen.getByRole('button', { name: /Delta/ })).toHaveClass('lock')
    expect(screen.getByRole('button', { name: /Alpha/ })).toBeDisabled()
  })
  it('disables answers once the server deadline has passed', () => {
    renderQ(view({ deadline_at: Date.now() - 1 }))
    screen.getAllByRole('button').forEach((b) => expect(b).toBeDisabled())
    expect(screen.getByText(/Time’s up/)).toBeInTheDocument()
  })
})

import { RevealScreen } from './screens'

describe('RevealScreen blurb', () => {
  const reveal = (over: Partial<View> = {}) => view({
    phase: 'reveal', correct: 'Alpha', next_at: Date.now() + 8000, leaderboard: [], result: { choice: 'Alpha', correct: true, ms: 1000, base: 125, bonus: 40, points: 165 },
    ...over,
  })
  const renderR = (v: View) => render(<CityProvider city={city}><RevealScreen view={v} offset={0} /></CityProvider>)

  it('shows the explanation and a source link that opens in a new tab', () => {
    renderR(reveal({ explanation: 'Because of history.', source_url: 'https://example.org/fact' }))
    expect(screen.getByText('Because of history.')).toBeInTheDocument()
    const link = screen.getByRole('link', { name: /Read the source/ })
    expect(link).toHaveAttribute('href', 'https://example.org/fact')
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', expect.stringContaining('noopener'))
  })
  it('shows just the blurb when there is no source, and nothing when there is neither', () => {
    const { unmount } = renderR(reveal({ explanation: 'Only a blurb.' }))
    expect(screen.getByText('Only a blurb.')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /source/ })).not.toBeInTheDocument()
    unmount()
    renderR(reveal())
    expect(document.querySelector('.blurb')).toBeNull()
  })
})

describe('scoring feedback', () => {
  it('announces the double-points question and the current streak', () => {
    renderQ(view({ double: true, streak: 3 }))
    expect(screen.getByRole('note')).toHaveTextContent(/worth double/i)
    expect(screen.getByText(/🔥 3/)).toBeInTheDocument()
  })
  it('shows no banner on an ordinary question', () => {
    renderQ(view())
    expect(screen.queryByRole('note')).toBeNull()
  })
  it('itemises speed, streak and double on a right answer', () => {
    render(<ScorePop base={125} bonus={30} streakBonus={20} multiplier={2} streak={3} />)
    expect(screen.getByRole('status')).toHaveTextContent('+125 +30 SPEED +20 STREAK ×2')
    expect(screen.getByText(/3 in a row/)).toBeInTheDocument()
  })
  it('shows places gained and lost on the reveal leaderboard', () => {
    const e = (id: string, name: string, rank: number, moved: number) => ({ id, name, score: 100, total_ms: 1, rank, delta: 50, moved })
    render(<Leaderboard entries={[e('a', 'Ann', 1, 2), e('b', 'Ben', 2, -1), e('c', 'Cy', 3, 0)]} />)
    expect(screen.getByLabelText('up 2')).toHaveTextContent('▲2')
    expect(screen.getByLabelText('down 1')).toHaveTextContent('▼1')
  })
  it('lists the awards, and nothing when there are none', () => {
    const { container, rerender } = render(<Awards awards={[{ key: 'fast', title: 'Quick draw', name: 'Ann', detail: '2.1s per answer' }]} />)
    expect(screen.getByText('Quick draw')).toBeInTheDocument()
    rerender(<Awards awards={[]} />)
    expect(container).toBeEmptyDOMElement()
  })
})

describe('FinalScreen play again', () => {
  const final = (over: Partial<View> = {}) => view({ phase: 'final', leaderboard: [{ id: 'p', name: 'Dev', score: 100, rank: 1 }] as View['leaderboard'], ...over })
  const renderF = (v: View, onRematch = vi.fn()) =>
    render(<CityProvider city={city}><FinalScreen view={v} onHome={vi.fn()} onRematch={onRematch} /></CityProvider>)

  it('gives the host a Play again button', async () => {
    const onRematch = vi.fn()
    renderF(final({ is_host: true }), onRematch)
    await userEvent.click(screen.getByRole('button', { name: 'Play again' }))
    expect(onRematch).toHaveBeenCalledTimes(1)
  })
  it('tells other players the host decides', () => {
    renderF(final({ is_host: false }))
    expect(screen.queryByRole('button', { name: 'Play again' })).toBeNull()
    expect(screen.getByText(/host can start another game/i)).toBeInTheDocument()
  })
})
