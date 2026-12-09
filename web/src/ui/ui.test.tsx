import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { CountdownRing } from './CountdownRing'
import { Leaderboard } from './Leaderboard'
import { ScorePop } from './ScorePop'

describe('CountdownRing', () => {
  it('shows whole seconds remaining, rounded up, and exposes a timer role', () => {
    render(<CountdownRing remainingMs={6200} totalMs={10000} />)
    expect(screen.getByRole('timer')).toHaveAttribute('aria-label', '7 seconds left')
    expect(screen.getByRole('timer')).toHaveStyle({ '--p': '0.62' })
  })
  it('goes into the low (red) state for the last 3 seconds only', () => {
    const { rerender } = render(<CountdownRing remainingMs={3001} totalMs={10000} />)
    expect(screen.getByRole('timer')).not.toHaveClass('low')
    rerender(<CountdownRing remainingMs={3000} totalMs={10000} />)
    expect(screen.getByRole('timer')).toHaveClass('low')
    rerender(<CountdownRing remainingMs={0} totalMs={10000} />)
    expect(screen.getByRole('timer')).not.toHaveClass('low')
  })
})

describe('Leaderboard', () => {
  const entries = [
    { id: 'a', name: 'Dev', score: 300, total_ms: 1, rank: 1, delta: 150 },
    { id: 'b', name: 'Maria', score: 200, total_ms: 2, rank: 2, delta: null },
    { id: 'c', name: 'Sam', score: 100, total_ms: 3, rank: 3, delta: 0 },
  ]
  it('renders in the order given, highlights me, and shows only positive deltas', () => {
    render(<Leaderboard entries={entries} meId="b" />)
    const rows = screen.getAllByRole('listitem')
    expect(rows.map((r) => r.querySelector('.name')?.textContent)).toEqual(['Dev', 'Maria', 'Sam'])
    expect(rows[1]).toHaveClass('me')
    expect(screen.getByText('+150')).toBeInTheDocument()
    expect(screen.queryByText('+0')).not.toBeInTheDocument()
  })
  it('limits rows and shows correctness marks', () => {
    render(<Leaderboard entries={entries} limit={2} marks={{ a: true, b: false }} />)
    expect(screen.getAllByRole('listitem')).toHaveLength(2)
    expect(screen.getByLabelText('correct')).toBeInTheDocument()
    expect(screen.getByLabelText('wrong')).toBeInTheDocument()
  })
})

describe('ScorePop', () => {
  it('shows the speed bonus only when there is one', () => {
    const { rerender } = render(<ScorePop base={125} bonus={42} />)
    expect(screen.getByRole('status')).toHaveTextContent('+125 +42 SPEED')
    rerender(<ScorePop base={125} bonus={0} />)
    expect(screen.getByRole('status')).not.toHaveTextContent('SPEED')
  })
})
