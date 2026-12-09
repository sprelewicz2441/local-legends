import { render, screen, waitFor } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { QrCode } from './QrCode'

describe('QrCode', () => {
  it('renders an SVG labelled with the target URL', async () => {
    const { container } = render(<QrCode value="https://locallegends.me/buffalo/join/ABCD" />)
    await waitFor(() => expect(container.querySelector('svg')).not.toBeNull())
    expect(screen.getByRole('img')).toHaveAttribute('aria-label', expect.stringContaining('/buffalo/join/ABCD'))
  })
})
