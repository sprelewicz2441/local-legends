import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes, useLocation } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from '../lib/auth'
import { CityProvider } from '../lib/city'
import { saveDaily } from '../lib/daily'
import { saveLastSolo, saveRun } from '../lib/runs'
import type { DailyInfo, RunView } from '../lib/types'
import { RunPage } from './RunPage'

const city = { slug: 'buffalo', name: 'Buffalo, NY', theme: { primary: '#000000', accent: '#000000', deep: '#000000', highlight: '#000000' }, topics: [] }
const finished: RunView = {
  id: 7, token: 'rt', kind: 'solo', phase: 'finished', server_now: Date.now(), index: 1, total: 2, score: 300, correct_count: 2, question_ms: 10000,
  summary: { score: 300, correct_count: 2, total: 2, total_ms: 1, answers: [{ prompt: 'Q1', correct_answer: 'A', choice: 'A', correct: true, points: 150 }, { prompt: 'Q2', correct_answer: 'B', choice: 'B', correct: true, points: 150 }] },
}
const daily = (over: Partial<DailyInfo> = {}): DailyInfo => ({ date: '2026-12-16', number: 4, next_at: Date.now() + 3600_000, count: 5, players: 0, streak: null, run: null, ...over })

let posts: { url: string; body: unknown }[]
function mock(info: DailyInfo) {
  vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => {
    if (init?.method === 'POST') { posts.push({ url, body: JSON.parse(String(init.body)) }); return { ok: true, status: 201, json: async () => ({ ...finished, id: 8, token: 'new', phase: 'question', summary: undefined }) } }
    const data = url.includes('/daily') ? info : url.includes('/runs/') ? finished : {}
    return { ok: true, status: 200, json: async () => data }
  }))
}
function Where() { return <p data-testid="where">{useLocation().pathname}</p> }
const open = () => render(
  <AuthProvider><CityProvider city={city}><MemoryRouter initialEntries={['/buffalo/run/7']}><Where />
    <Routes><Route path="/:citySlug/run/:id" element={<RunPage />} /></Routes></MemoryRouter></CityProvider></AuthProvider>,
)

beforeEach(() => { localStorage.clear(); sessionStorage.clear(); posts = []; saveRun({ id: 7, token: 'rt', back: '/buffalo/solo' }) })
afterEach(() => vi.unstubAllGlobals())

describe('Solo results', () => {
  it('plays the same game again in one tap', async () => {
    saveLastSolo('buffalo', { topic_slugs: ['food'], difficulty: 'hard', count: 5 })
    mock(daily())
    open()
    await userEvent.click(await screen.findByRole('button', { name: 'Play again' }))
    await waitFor(() => expect(screen.getByTestId('where')).toHaveTextContent('/buffalo/run/8'))
    expect(posts[0].url).toBe('/api/v1/cities/buffalo/solo')
    expect(posts[0].body).toMatchObject({ settings: { topic_slugs: ['food'], difficulty: 'hard', count: 5 } })
  })
  it('falls back to the setup screen when there is nothing to repeat', async () => {
    mock(daily())
    open()
    expect(await screen.findByRole('link', { name: 'Play again' })).toHaveAttribute('href', '/buffalo/solo')
  })
  it('reminds you that today’s Daily is waiting, with your streak', async () => {
    mock(daily({ streak: 3 }))
    open()
    expect(await screen.findByText('Today’s Daily #4 is waiting')).toBeInTheDocument()
    expect(screen.getByText(/3 day streak/)).toBeInTheDocument()
  })
  it('says nothing once the Daily is done', async () => {
    saveDaily('buffalo', { date: '2026-12-16', id: 1, token: 't', done: true })
    mock(daily())
    open()
    await screen.findByRole('link', { name: 'Change settings' })
    await new Promise((r) => setTimeout(r, 60)) // let the Daily lookup finish
    expect(screen.queryByText(/Daily #4/)).toBeNull()
  })
})
