import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { CityProvider } from '../lib/city'
import { ShareBar } from '../ui/ShareBar'
import { ShareLanding } from './ShareLanding'

const city = { slug: 'buffalo', name: 'Buffalo, NY', theme: { primary: '#000000', accent: '#000000', deep: '#000000', highlight: '#000000' }, topics: [] }
const landing = (search: string) => render(
  <CityProvider city={city}><MemoryRouter initialEntries={[`/buffalo/share${search}`]}><ShareLanding /></MemoryRouter></CityProvider>,
)

afterEach(() => { vi.unstubAllGlobals() })

describe('ShareLanding', () => {
  it('shows a shared solo score with a button to beat it', () => {
    landing('?k=solo&s=1240&c=7&t=10')
    expect(screen.getByText('1,240')).toBeInTheDocument()
    expect(screen.getByText('7 of 10 right')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Beat it' })).toHaveAttribute('href', '/buffalo/solo')
  })
  it('points a party result at hosting and a match win at challenging a friend', () => {
    landing('?k=party&r=1&p=8')
    expect(screen.getByRole('link', { name: 'Host your own party' })).toHaveAttribute('href', '/buffalo/party')
  })
  it('falls back to a plain invitation when the link is garbled', () => {
    landing('?k=solo&s=<script>')
    expect(screen.getByRole('link', { name: 'Play Buffalo trivia' })).toBeInTheDocument()
  })
})

describe('ShareBar', () => {
  it('opens the share sheet with the text and link', async () => {
    const share = vi.fn().mockResolvedValue(undefined)
    vi.stubGlobal('navigator', { ...navigator, share })
    render(<ShareBar message={{ text: 'I won', url: 'https://x.test/a' }} />)
    await userEvent.click(screen.getByRole('button', { name: 'Share your result' }))
    expect(share).toHaveBeenCalledWith({ title: 'Local Legends', text: 'I won', url: 'https://x.test/a' })
  })
  it('copies text and link where there is no share sheet, and says so', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined)
    vi.stubGlobal('navigator', { clipboard: { writeText } })
    render(<ShareBar message={{ text: 'I won', url: 'https://x.test/a' }} />)
    await userEvent.click(screen.getByRole('button', { name: 'Share your result' }))
    expect(writeText).toHaveBeenCalledWith('I won\nhttps://x.test/a')
    expect(await screen.findByRole('status')).toHaveTextContent(/copied/i)
  })
})
