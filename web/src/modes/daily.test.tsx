import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes, useLocation } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from '../lib/auth'
import { CityProvider } from '../lib/city'
import { saveDaily } from '../lib/daily'
import type { DailyInfo, RunView } from '../lib/types'
import { DailyDone, DailyPage } from './DailyPage'
import { ModeHome } from './ModeHome'

const city = { slug: 'buffalo', name: 'Buffalo, NY', theme: { primary: '#000000', accent: '#000000', deep: '#000000', highlight: '#000000' }, topics: [] }
const info = (over: Partial<DailyInfo> = {}): DailyInfo => ({ date: '2026-12-16', number: 2, next_at: Date.now() + 3600_000, count: 5, players: 3, streak: null, run: null, ...over })
const finishedRun: RunView = {
  id: 9, token: 'tok', kind: 'daily', phase: 'finished', server_now: Date.now(), index: 4, total: 5, score: 640, correct_count: 4, question_ms: 10000,
  summary: { score: 640, correct_count: 4, total: 5, total_ms: 1, answers: [true, true, false, true, true].map((correct) => ({ prompt: 'Q', correct_answer: 'A', choice: 'A', correct, points: 1 })) },
  daily: { number: 2, date: '2026-12-16', players: 12, beat_pct: 58, streak: null, next_at: Date.now() + 3600_000, top: [{ name: 'Dan', score: 900 }, { name: null, score: 640 }] },
}

let calls: string[]
const respond = (data: unknown) => vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => { calls.push(`${init?.method ?? 'GET'} ${url}`); return { ok: true, status: 200, json: async () => (url.includes('/daily') ? data : {}) } }))
beforeEach(() => { calls = []; localStorage.clear() })
afterEach(() => vi.unstubAllGlobals())

function Where() { return <p data-testid="where">{useLocation().pathname}</p> }
const at = (path: string, ui: React.ReactNode) => render(
  <AuthProvider><CityProvider city={city}><MemoryRouter initialEntries={[path]}><Where /><Routes><Route path="/:citySlug/daily" element={ui} /><Route path="/:citySlug/run/:id" element={<p>run page</p>} /><Route path="/:citySlug" element={ui} /></Routes></MemoryRouter></CityProvider></AuthProvider>,
)

describe('DailyPage', () => {
  it('introduces today’s challenge and starts it on tap', async () => {
    vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => {
      calls.push(`${init?.method ?? 'GET'} ${url}`)
      const data = url.endsWith('/daily/start') ? { ...finishedRun, phase: 'question', id: 11, token: 'new' } : url.includes('/daily') ? info() : {}
      return { ok: true, status: 200, json: async () => data }
    }))
    at('/buffalo/daily', <DailyPage />)
    expect(await screen.findByText('Daily #2')).toBeInTheDocument()
    expect(screen.getByText(/same 5 questions/)).toBeInTheDocument()
    expect(screen.getByText(/3 people have played so far/)).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: /Play today/ }))
    await waitFor(() => expect(screen.getByTestId('where')).toHaveTextContent('/buffalo/run/11'))
    expect(calls).toContain('POST /api/v1/cities/buffalo/daily/start')
  })
  it('sends you straight back to a run you already started today (one try)', async () => {
    saveDaily('buffalo', { date: '2026-12-16', id: 5, token: 't' })
    respond(info())
    at('/buffalo/daily', <DailyPage />)
    await waitFor(() => expect(screen.getByTestId('where')).toHaveTextContent('/buffalo/run/5'))
  })
  it('shows a signed-in player’s run from the server, even on a new device', async () => {
    respond(info({ run: { ...finishedRun, id: 21 } }))
    at('/buffalo/daily', <DailyPage />)
    await waitFor(() => expect(screen.getByTestId('where')).toHaveTextContent('/buffalo/run/21'))
  })
  it('shows a streak when you have one', async () => {
    respond(info({ streak: 4 }))
    at('/buffalo/daily', <DailyPage />)
    expect(await screen.findByText(/4 day streak/)).toBeInTheDocument()
  })
})

describe('DailyDone', () => {
  it('shows score, streak, percentile, top scores and a share button', () => {
    at('/buffalo/daily', <DailyDone run={finishedRun} />)
    expect(screen.getByText('640', { selector: '.intro-title' })).toBeInTheDocument()
    expect(screen.getByText((_, el) => el?.tagName === 'P' && el.textContent === 'You got 4 of 5 right.')).toBeInTheDocument()
    expect(screen.getByText(/58%/)).toBeInTheDocument()
    expect(screen.getByText('Guest')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Share your result' })).toBeInTheDocument()
    expect(screen.getByText(/Next daily in/)).toBeInTheDocument()
  })
  it('says how many have played until there are enough to compare', () => {
    at('/buffalo/daily', <DailyDone run={{ ...finishedRun, daily: { ...finishedRun.daily!, beat_pct: null, players: 1, top: [] } }} />)
    expect(screen.getByText(/1 person has played today/)).toBeInTheDocument()
  })
  it('counts the finished day toward the device streak', () => {
    at('/buffalo/daily', <DailyDone run={finishedRun} />)
    expect(screen.getByText(/1 day streak/)).toBeInTheDocument()
    expect(JSON.parse(localStorage.getItem('ll:daily:buffalo') ?? '{}')).toMatchObject({ date: '2026-12-16', done: true })
  })
})

describe('Daily on the home menu', () => {
  it('sits second, under Challenge, and links to the daily', async () => {
    respond(info())
    at('/buffalo', <ModeHome />)
    const links = (await screen.findAllByRole('link')).filter((l) => l.classList.contains('c-menu-item'))
    expect(links.map((l) => l.getAttribute('href'))).toEqual(['/buffalo/challenge', '/buffalo/daily', '/buffalo/party', '/buffalo/solo'])
    expect(links[1]).toHaveTextContent('Daily')
    await waitFor(() => expect(links[1]).toHaveTextContent(/same for everyone/))
  })
  it('says so when today’s is done', async () => {
    respond(info({ run: finishedRun }))
    at('/buffalo', <ModeHome />)
    expect(await screen.findByText(/Done for today/)).toBeInTheDocument()
  })
})
