import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from '../lib/auth'
import { CityProvider, type City } from '../lib/city'
import { ConsoleList, ConsoleScreen, ConsoleStepper } from '../ui/console'
import { CategoryScreen } from './CategoryScreen'
import { ChallengeNew } from './ChallengeNew'
import { SoloPage } from './SoloPage'
import { categorySummary, fmtTime } from './options'

const topics = [
  { slug: 'food', name: 'Food', icon: 'fork', category_group: 'a' }, { slug: 'sports', name: 'Sports', icon: 'trophy', category_group: 'a' }, { slug: 'arts', name: 'Arts', icon: 'mask', category_group: 'a' },
]
const city: City = { slug: 'buffalo', name: 'Buffalo, NY', theme: { primary: '#2f6bff', accent: '#ff3b4e', deep: '#0a1230', highlight: '#ffc83d' }, topics }

let calls: { url: string; method: string; body?: string }[]
function mockApi(handler: (url: string, init?: RequestInit) => unknown) {
  calls = []
  vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => {
    calls.push({ url, method: init?.method ?? 'GET', body: init?.body as string | undefined })
    return { ok: true, status: 200, json: async () => handler(url, init) }
  }))
}
const renderAt = (path: string, routes: React.ReactNode) =>
  render(<AuthProvider><CityProvider city={city}><MemoryRouter initialEntries={[path]}><Routes>{routes}</Routes></MemoryRouter></CityProvider></AuthProvider>)

beforeEach(() => { localStorage.clear(); sessionStorage.clear() })
afterEach(() => vi.unstubAllGlobals())

describe('helpers', () => {
  it('formats times and category summaries', () => {
    expect(fmtTime(90)).toBe('1:30')
    expect(fmtTime(300)).toBe('5:00')
    expect(categorySummary(topics, [])).toBe('All')
    expect(categorySummary(topics, ['food'])).toBe('Food')
    expect(categorySummary(topics, ['food', 'arts'])).toBe('Food, Arts')
    expect(categorySummary(topics, ['food', 'sports', 'arts'])).toBe('All')
  })
})

describe('ConsoleScreen', () => {
  it('does not carry one screen\'s help line onto the next', async () => {
    const Row = ({ title, hint }: { title: string; hint: string }) => (
      <ConsoleScreen title={title}><ConsoleList><ConsoleStepper label="X" hint={hint} options={[{ value: 1, label: 'one' }]} value={1} onChange={() => undefined} /></ConsoleList></ConsoleScreen>
    )
    const { rerender } = render(<Row title="First" hint="first help" />)
    expect(await screen.findByText('first help')).toBeInTheDocument()
    rerender(<Row title="Second" hint="second help" />)
    expect(screen.queryByText('first help')).toBeNull()
  })
})

describe('CategoryScreen', () => {
  it('has Select all and Clear', async () => {
    const onChange = vi.fn()
    render(<CategoryScreen topics={topics} selected={['food']} onChange={onChange} onDone={() => undefined} />)
    await userEvent.click(screen.getByRole('button', { name: 'Select all' }))
    expect(onChange).toHaveBeenLastCalledWith(['food', 'sports', 'arts'])
    await userEvent.click(screen.getByRole('button', { name: 'Clear' }))
    expect(onChange).toHaveBeenLastCalledWith([])
    await userEvent.click(screen.getByRole('button', { name: /Sports/ }))
    expect(onChange).toHaveBeenLastCalledWith(['food', 'sports'])
  })

  it('disables Select all once everything is picked', () => {
    render(<CategoryScreen topics={topics} selected={['food', 'sports', 'arts']} onChange={() => undefined} onDone={() => undefined} />)
    expect(screen.getByRole('button', { name: 'Select all' })).toBeDisabled()
  })
})

describe('SoloPage setup', () => {
  it('steps through settings with the arrows and starts a timed game', async () => {
    mockApi((url) => (url.endsWith('/solo') ? { id: 3, token: 'tk', phase: 'question', index: 0, total: 120, score: 0, correct_count: 0, question_ms: 120000, server_now: Date.now(), timed: true } : {}))
    renderAt('/buffalo/solo', <><Route path="/:citySlug/solo" element={<SoloPage />} /><Route path="/:citySlug/run/:id" element={<p>player</p>} /></>)
    expect(screen.getByRole('group', { name: /Mode: Rounds/ })).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: 'Next Mode' }))
    expect(screen.getByRole('group', { name: /Mode: Timed/ })).toBeInTheDocument()
    expect(screen.getByRole('group', { name: /Time: 2:00/ })).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: 'Next Time' }))
    await userEvent.click(screen.getByRole('button', { name: /Start/ }))
    await waitFor(() => expect(screen.getByText('player')).toBeInTheDocument())
    const body = JSON.parse(calls.find((c) => c.url.endsWith('/solo'))!.body!)
    expect(body.settings).toMatchObject({ format: 'timed', time_limit_s: 180 })
  })

  it('works from the keyboard', async () => {
    mockApi(() => ({}))
    renderAt('/buffalo/solo', <Route path="/:citySlug/solo" element={<SoloPage />} />)
    const row = screen.getByRole('group', { name: /Mode: Rounds/ })
    row.focus()
    await userEvent.keyboard('{ArrowRight}')
    expect(screen.getByRole('group', { name: /Mode: Timed/ })).toBeInTheDocument()
    await userEvent.keyboard('{ArrowDown}')
    expect(screen.getByRole('group', { name: /Time:/ })).toHaveFocus()
  })

  it('opens the category screen from the Categories row', async () => {
    mockApi(() => ({}))
    renderAt('/buffalo/solo', <Route path="/:citySlug/solo" element={<SoloPage />} />)
    await userEvent.click(screen.getByRole('button', { name: /Categories/ }))
    await userEvent.click(screen.getByRole('button', { name: 'Select all' }))
    await userEvent.click(screen.getByRole('button', { name: /Done/ }))
    expect(screen.getByRole('button', { name: /Categories.*All/ })).toBeInTheDocument()
  })
})

describe('ChallengeNew', () => {
  const signedIn = { id: 1, name: 'Ann', email: 'a@b.co' }
  beforeEach(() => localStorage.setItem('ll:user-token', 'tok'))
  const handler = (friends: { id: number; name: string }[]) => (url: string) => {
    if (url.endsWith('/me/friends')) return { friends }
    if (url.endsWith('/me')) return signedIn
    if (url.endsWith('/challenges')) return { token: 'ct' }
    return {}
  }

  it('puts friends first and challenges one directly', async () => {
    mockApi(handler([{ id: 9, name: 'Ben' }]))
    renderAt('/buffalo/challenge/new', <><Route path="/:citySlug/challenge/new" element={<ChallengeNew />} /><Route path="/:citySlug/c/:token" element={<p>match</p>} /></>)
    const ben = await screen.findByRole('radio', { name: /Ben/ })
    const someoneNew = screen.getByRole('radio', { name: /Someone new/ })
    expect(ben.compareDocumentPosition(someoneNew) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy()
    expect(ben).toHaveAttribute('aria-checked', 'true')
    await userEvent.click(screen.getByRole('button', { name: /Challenge Ben/ }))
    await waitFor(() => expect(screen.getByText('match')).toBeInTheDocument())
    expect(JSON.parse(calls.find((c) => c.url.endsWith('/challenges'))!.body!)).toMatchObject({ friend_id: 9, format: 'rounds' })
  })

  it('shows the invite buttons on the setup screen for someone new, and creates the game when one is tapped', async () => {
    mockApi(handler([]))
    renderAt('/buffalo/challenge/new', <><Route path="/:citySlug/challenge/new" element={<ChallengeNew />} /><Route path="/:citySlug/c/:token" element={<p>match</p>} /></>)
    await screen.findByRole('button', { name: 'Text' })
    for (const n of ['Share…', 'Copy link', 'Email']) expect(screen.getByRole('button', { name: n })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /^Create game/ })).toBeNull()
    await userEvent.click(screen.getByRole('button', { name: 'Next Mode' })) // timed
    Object.assign(navigator, { clipboard: { writeText: vi.fn(async () => undefined) } })
    await userEvent.click(screen.getByRole('button', { name: 'Copy link' }))
    await waitFor(() => expect(screen.getByText('match')).toBeInTheDocument())
    const body = JSON.parse(calls.find((c) => c.url.endsWith('/challenges'))!.body!)
    expect(body).toMatchObject({ format: 'timed', time_limit_seconds: 120 })
    expect(body.friend_id).toBeUndefined()
    expect(navigator.clipboard.writeText).toHaveBeenCalledWith(expect.stringContaining('/buffalo/c/ct'))
  })
})
