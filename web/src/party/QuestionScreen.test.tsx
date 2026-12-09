import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it, vi } from 'vitest'
import { CityProvider } from '../lib/city'
import type { View } from '../lib/types'
import { QuestionScreen } from './screens'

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
