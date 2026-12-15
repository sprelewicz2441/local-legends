import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { Backdrop } from './Backdrop'
import { Wordmark } from './Wordmark'

describe('art direction pieces', () => {
  it('draws the night scene as decoration only: hidden from assistive tech, both skyline compositions present', () => {
    const { container } = render(<Backdrop />)
    expect(container.querySelector('.backdrop')).toHaveAttribute('aria-hidden', 'true')
    expect(container.querySelectorAll('svg.bd-sky')).toHaveLength(2)
    expect(container.querySelectorAll('.bd-sky path.bd-near')).toHaveLength(2)
  })
  it('gives every skyline its own filter and clip ids, so the two svgs never collide', () => {
    const { container } = render(<Backdrop />)
    const ids = [...container.querySelectorAll('[id]')].map((e) => e.id)
    expect(new Set(ids).size).toBe(ids.length)
  })
  it('puts the city name under the title lockup', () => {
    render(<Wordmark city="Buffalo, NY" />)
    expect(screen.getByText('Legends')).toBeInTheDocument()
    expect(screen.getByText('Buffalo, NY')).toBeInTheDocument()
  })
})
