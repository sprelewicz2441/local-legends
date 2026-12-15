import { act, render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from '../lib/auth'
import { CityProvider, type City } from '../lib/city'
import { saveRun } from '../lib/runs'
import type { Challenge, RunView } from '../lib/types'
import { ChallengePage } from './ChallengePage'
import { ModeHome } from './ModeHome'
import { RunPage } from './RunPage'
import { SignInPage } from './SignInPage'

const city: City = { slug: 'buffalo', name: 'Buffalo, NY', theme: { primary: '#2f6bff', accent: '#ff3b4e', deep: '#0a1230', highlight: '#ffc83d' }, topics: [] }

type Handler = (url: string, init?: RequestInit) => unknown
let calls: { url: string; method: string; body?: string; headers: Record<string, string> }[]
function mockApi(handler: Handler) {
  calls = []
  vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => {
    calls.push({ url, method: init?.method ?? 'GET', body: init?.body as string | undefined, headers: (init?.headers ?? {}) as Record<string, string> })
    const out = handler(url, init)
    if (out instanceof Error) return { ok: false, status: 422, json: async () => ({ error: 'bad', message: out.message }) }
    return { ok: true, status: 200, json: async () => out }
  }))
}

function renderAt(path: string, routes: React.ReactNode) {
  return render(
    <AuthProvider><CityProvider city={city}><MemoryRouter initialEntries={[path]}><Routes>{routes}</Routes></MemoryRouter></CityProvider></AuthProvider>,
  )
}

const question = (over: Partial<RunView> = {}): RunView => ({
  id: 7, token: 'rt', kind: 'solo', phase: 'question', server_now: Date.now(), index: 0, total: 2, score: 0, correct_count: 0, question_ms: 10_000,
  prompt: 'Which river?', options: ['Niagara', 'Hudson', 'Erie', 'Ohio'], deadline_at: Date.now() + 10_000, ...over,
})

beforeEach(() => { localStorage.clear(); sessionStorage.clear() })
afterEach(() => vi.unstubAllGlobals())

describe('ModeHome', () => {
  it('offers the three ways to play', () => {
    mockApi(() => ({}))
    renderAt('/buffalo', <Route path="/:citySlug" element={<ModeHome />} />)
    expect(screen.getByRole('link', { name: /Party/ })).toHaveAttribute('href', '/buffalo/party')
    expect(screen.getByRole('link', { name: /Solo/ })).toHaveAttribute('href', '/buffalo/solo')
    expect(screen.getByRole('link', { name: /Challenge/ })).toHaveAttribute('href', '/buffalo/challenge')
  })
})

describe('SignInPage', () => {
  const routes = <><Route path="/:citySlug/signin" element={<SignInPage />} /><Route path="/:citySlug" element={<p>home</p>} /><Route path="/:citySlug/challenge" element={<p>challenge home</p>} /></>

  it('emails a code, then signs in with it and goes on to where you were headed', async () => {
    mockApi((url) => (url.endsWith('/auth/verify') ? { token: 'tok', user: { id: 1, email: 'a@b.co', name: 'Ann' } } : url.endsWith('/auth/code') ? {} : { id: 1, email: 'a@b.co', name: 'Ann' }))
    renderAt('/buffalo/signin?next=/buffalo/challenge', routes)
    await userEvent.type(screen.getByLabelText('Email'), 'a@b.co')
    await userEvent.click(screen.getByRole('button', { name: 'Email me a code' }))
    expect(JSON.parse(calls.find((c) => c.url.endsWith('/auth/code'))!.body!)).toMatchObject({ email: 'a@b.co' })
    await userEvent.type(await screen.findByLabelText('Sign-in code'), '123456')
    await userEvent.click(screen.getByRole('button', { name: 'Sign in' }))
    expect(await screen.findByText('challenge home')).toBeInTheDocument()
    expect(localStorage.getItem('ll:user-token')).toBe('tok')
  })

  it('signs in straight away from the emailed link', async () => {
    mockApi(() => ({ token: 'tok2', user: { id: 1, email: 'a@b.co', name: 'Ann' } }))
    renderAt('/buffalo/signin?email=a%40b.co&code=654321&next=/buffalo/challenge', routes)
    expect(await screen.findByText('challenge home')).toBeInTheDocument()
    expect(JSON.parse(calls[0].body!)).toMatchObject({ email: 'a@b.co', code: '654321' })
  })

  it('shows the server message when the code is wrong', async () => {
    mockApi(() => new Error('That code didn’t work. It may have expired.'))
    renderAt('/buffalo/signin?email=a%40b.co&code=000000', routes)
    expect(await screen.findByRole('alert')).toHaveTextContent('didn’t work')
  })

  it('does not follow a "next" that leaves the site', async () => {
    mockApi(() => ({ token: 't', user: { id: 1, email: 'a@b.co', name: 'Ann' } }))
    renderAt('/buffalo/signin?email=a%40b.co&code=111111&next=https://evil.example', routes)
    expect(await screen.findByText('home')).toBeInTheDocument()
  })
})

describe('RunPage (solo)', () => {
  const routes = <Route path="/:citySlug/run/:id" element={<RunPage />} />

  it('plays through: answer, see the result, next, then a final score with your best', async () => {
    saveRun({ id: 7, token: 'rt', back: '/buffalo/solo' })
    let step = 0
    mockApi((url) => {
      if (url.endsWith('/answer')) return question({ phase: 'reveal', correct: 'Niagara', score: 165, correct_count: 1, last: false, result: { choice: 'Niagara', correct: true, ms: 2000, points: 165, base: 125, bonus: 40 } })
      if (url.endsWith('/next')) { step++; return question({ phase: 'finished', score: 165, correct_count: 1, summary: { score: 165, correct_count: 1, total: 2, total_ms: 9000, answers: [{ prompt: 'Which river?', correct_answer: 'Niagara', choice: 'Niagara', correct: true, points: 165 }] } }) }
      return question()
    })
    renderAt('/buffalo/run/7', routes)
    await userEvent.click(await screen.findByRole('button', { name: /Niagara/ }))
    expect(await screen.findByText('Next question')).toBeInTheDocument()
    expect(calls.find((c) => c.url.endsWith('/answer'))!.headers['X-Run-Token']).toBe('rt')
    await userEvent.click(screen.getByRole('button', { name: 'Next question' }))
    expect(await screen.findByText('First score on the board')).toBeInTheDocument()
    expect(step).toBe(1)
    expect(screen.getByText('165')).toBeInTheDocument()
    expect(JSON.parse(localStorage.getItem('ll:solo-best:buffalo')!)).toMatchObject({ score: 165 })
  })

  it('closes an unanswered question itself once the time and grace period are over', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    saveRun({ id: 7, token: 'rt', back: '/buffalo/solo' })
    let resynced = false
    mockApi(() => {
      if (calls.length > 1) { resynced = true; return question({ phase: 'reveal', correct: 'Niagara', last: false, result: { choice: null, correct: false, ms: 10_000, points: 0, base: 0, bonus: 0 } }) }
      return question({ deadline_at: Date.now() + 1000 })
    })
    renderAt('/buffalo/run/7', routes)
    await screen.findByText('Which river?')
    await act(async () => { await vi.advanceTimersByTimeAsync(1200) }) // the question runs out
    await act(async () => { await vi.advanceTimersByTimeAsync(2500) }) // then the grace period
    await waitFor(() => expect(resynced).toBe(true))
    expect(await screen.findByText('No answer')).toBeInTheDocument()
    vi.useRealTimers()
  })

  it('returns to the start when there is no saved run', () => {
    mockApi(() => ({}))
    renderAt('/buffalo/run/99', <><Route path="/:citySlug/run/:id" element={<RunPage />} /><Route path="/:citySlug" element={<p>start</p>} /></>)
    expect(screen.getByText('start')).toBeInTheDocument()
  })
})

describe('ChallengePage', () => {
  const routes = <><Route path="/:citySlug/c/:token" element={<ChallengePage />} /><Route path="/:citySlug/run/:id" element={<p>playing</p>} /></>
  const base: Challenge = {
    token: 'tok', status: 'open', city_slug: 'buffalo', format: 'rounds', time_limit_seconds: null, rounds_total: 3, questions_per_round: 5, difficulty: 'mixed', topic_slugs: [],
    turn_hours: 24, wins_needed: 2, creator: { id: 1, name: 'Ann' }, opponent: null, winner: null, created_at: '2026-12-14T00:00:00Z', finished_at: null,
    you: null, can_accept: false,
  }
  const signedIn = () => { localStorage.setItem('ll:user-token', 'u') }

  it('shows a stranger the invite and asks them to sign in to accept', async () => {
    mockApi(() => base)
    renderAt('/buffalo/c/tok', routes)
    expect(await screen.findByText(/wants to play you head-to-head/)).toBeInTheDocument()
    expect(screen.getByText(/Best of 3 · 5 questions/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Sign in to accept' })).toHaveAttribute('href', expect.stringContaining('/buffalo/signin?next='))
  })

  it('lets a signed-in friend accept', async () => {
    signedIn()
    mockApi((url) => {
      if (url.endsWith('/me')) return { id: 2, email: 'b@b.co', name: 'Ben' }
      if (url.endsWith('/accept')) return { ...base, status: 'active', you: 'opponent', opponent: { id: 2, name: 'Ben' }, your_wins: 0, their_wins: 0, my_turn: true, rounds: [{ number: 1, status: 'open', deadline_at: null, winner_id: null, you_done: false, you_started: false, they_done: false, your_score: null, their_score: null, your_correct: null, their_correct: null, total: 5 }] }
      return { ...base, can_accept: true }
    })
    renderAt('/buffalo/c/tok', routes)
    await userEvent.click(await screen.findByRole('button', { name: 'Accept the challenge' }))
    expect(await screen.findByRole('button', { name: 'Play round 1' })).toBeInTheDocument()
    expect(screen.getByText('vs Ann')).toBeInTheDocument()
  })

  it('shows the creator a share button while waiting, and starts their turn', async () => {
    signedIn()
    const round = { number: 1, status: 'open' as const, deadline_at: null, winner_id: null, you_done: false, you_started: false, they_done: false, your_score: null, their_score: null, your_correct: null, their_correct: null, total: 5 }
    mockApi((url) => {
      if (url.endsWith('/me')) return { id: 1, email: 'a@b.co', name: 'Ann' }
      if (url.endsWith('/start')) return question({ kind: 'challenge', id: 9, token: 'run9' })
      return { ...base, you: 'creator', my_turn: true, your_wins: 0, their_wins: 0, rounds: [round] }
    })
    renderAt('/buffalo/c/tok', routes)
    const text = await screen.findByRole('link', { name: 'Text' })
    expect(text.getAttribute('href')).toMatch(/^sms:\?&body=.*%2Fbuffalo%2Fc%2F/)
    expect(screen.getByRole('link', { name: 'Email' }).getAttribute('href')).toMatch(/^mailto:/)
    expect(screen.getByRole('button', { name: 'Share…' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Copy link' })).toBeInTheDocument()
    expect(screen.getByText(/\/buffalo\/c\/tok/)).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: 'Play round 1' }))
    expect(await screen.findByText('playing')).toBeInTheDocument()
    expect(JSON.parse(localStorage.getItem('ll:run:9')!)).toMatchObject({ token: 'run9', back: '/buffalo/c/tok' })
  })

  it('shows round results and the winner, and hides nothing it should not', async () => {
    signedIn()
    mockApi((url) => {
      if (url.endsWith('/me')) return { id: 1, email: 'a@b.co', name: 'Ann' }
      return {
        ...base, status: 'finished', you: 'creator', opponent: { id: 2, name: 'Ben' }, winner: { id: 1, name: 'Ann' }, your_wins: 2, their_wins: 0, my_turn: false,
        rounds: [1, 2].map((n) => ({ number: n, status: 'done', deadline_at: null, winner_id: 1, you_done: true, you_started: true, they_done: true, your_score: 480, their_score: 120, your_correct: 4, their_correct: 1, total: 5 })),
      }
    })
    renderAt('/buffalo/c/tok', routes)
    expect(await screen.findByText('You won the match!')).toBeInTheDocument()
    expect(screen.getAllByText(/480 – 120 · You won/)).toHaveLength(2)
  })

  it('says when there is nothing to do but wait, and offers a nudge', async () => {
    signedIn()
    mockApi((url) => {
      if (url.endsWith('/me')) return { id: 1, email: 'a@b.co', name: 'Ann' }
      if (url.endsWith('/nudge')) return {}
      return { ...base, status: 'active', you: 'creator', opponent: { id: 2, name: 'Ben' }, my_turn: false, can_nudge: true, your_wins: 0, their_wins: 0,
        rounds: [{ number: 1, status: 'open', deadline_at: new Date(Date.now() + 3 * 3_600_000).toISOString(), winner_id: null, you_done: true, you_started: true, they_done: false, your_score: 400, their_score: null, your_correct: 3, their_correct: null, total: 5 }] }
    })
    renderAt('/buffalo/c/tok', routes)
    expect(await screen.findByText('Waiting for Ben to play round 1.')).toBeInTheDocument()
    await userEvent.click(screen.getByRole('button', { name: 'Remind Ben' }))
    expect(await screen.findByText('Reminder sent to Ben.')).toBeInTheDocument()
  })
})
