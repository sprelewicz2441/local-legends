import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Outlet, Route, Routes } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AUTH_LOST, adminApi, getToken, setToken } from './adminApi'
import { ReviewPage } from './ReviewPage'
import { SourceBadge } from './SourceBadge'
import type { AdminMeta, AdminQuestion } from './types'

const meta: AdminMeta = { cities: [{ slug: 'buffalo', name: 'Buffalo' }], topics: [{ slug: 'history', name: 'History', icon: 'column', category_group: 'history' }], generation_enabled: true, model: 'm' }
const mk = (id: number, over: Partial<AdminQuestion> = {}): AdminQuestion => ({
  id, city_slug: 'buffalo', prompt: `Question ${id}?`, correct_answer: `Right ${id}`, wrong_answers: ['W1', 'W2', 'W3'], explanation: 'Because.',
  source_url: 'https://www.example.org/page', source_verified: true, status: 'draft', difficulty: 2, generated_by: 'ai', batch_id: 1, topics: ['history'],
  times_served: 0, percent_correct: null, avg_answer_ms: null, flags: [], reviewed_at: null, ...over,
})

let calls: { url: string; method: string }[]
function mockFetch(drafts: AdminQuestion[]) {
  calls = []
  vi.stubGlobal('fetch', vi.fn(async (url: string, init?: RequestInit) => {
    calls.push({ url, method: init?.method ?? 'GET' })
    const ok = (body: unknown) => ({ ok: true, status: 200, json: async () => body })
    if (url.includes('/questions?')) return ok({ questions: drafts, total: drafts.length, page: 1, per_page: 50, counts: {} })
    if (url.includes('/reset')) return ok(drafts[0])
    return ok({})
  }))
}

const renderReview = () => render(
  <MemoryRouter initialEntries={['/admin/review']}>
    <Routes><Route element={<Outlet context={{ meta }} />}><Route path="/admin/review" element={<ReviewPage />} /></Route></Routes>
  </MemoryRouter>,
)

describe('ReviewPage', () => {
  beforeEach(() => localStorage.clear())
  afterEach(() => vi.unstubAllGlobals())

  it('shows the first draft with its source and marks the correct answer', async () => {
    mockFetch([mk(1), mk(2)])
    renderReview()
    expect(await screen.findByText('Question 1?')).toBeInTheDocument()
    expect(screen.getByText('✓ Right 1')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /example\.org/ })).toHaveAttribute('href', 'https://www.example.org/page')
    expect(screen.getByText('2 drafts left')).toBeInTheDocument()
  })

  it('A approves, advancing to the next draft; R rejects', async () => {
    mockFetch([mk(1), mk(2), mk(3)])
    renderReview()
    await screen.findByText('Question 1?')
    await userEvent.keyboard('a')
    expect(await screen.findByText('Question 2?')).toBeInTheDocument()
    expect(calls.some((c) => c.url.endsWith('/questions/1/approve') && c.method === 'POST')).toBe(true)
    await userEvent.keyboard('r')
    expect(await screen.findByText('Question 3?')).toBeInTheDocument()
    expect(calls.some((c) => c.url.endsWith('/questions/2/reject'))).toBe(true)
  })

  it('U undoes the last decision by sending it back to draft', async () => {
    mockFetch([mk(1), mk(2)])
    renderReview()
    await screen.findByText('Question 1?')
    await userEvent.keyboard('a')
    await screen.findByText('Question 2?')
    await userEvent.keyboard('u')
    await waitFor(() => expect(calls.some((c) => c.url.endsWith('/questions/1/reset'))).toBe(true))
  })

  it('E opens the editor and shortcuts do not fire while typing', async () => {
    mockFetch([mk(1)])
    renderReview()
    await screen.findByText('Question 1?')
    await userEvent.keyboard('e')
    const box = await screen.findByLabelText('Question')
    await userEvent.type(box, 'ar')
    expect(calls.some((c) => c.url.includes('/approve') || c.url.includes('/reject'))).toBe(false)
    await userEvent.keyboard('{Escape}')
    expect(await screen.findByText('Question 1?')).toBeInTheDocument()
  })

  it('shows a done state when nothing is left', async () => {
    mockFetch([])
    renderReview()
    expect(await screen.findByText('All caught up')).toBeInTheDocument()
  })
})

describe('SourceBadge', () => {
  it('distinguishes sources Claude retrieved from ones it did not', () => {
    const { rerender } = render(<SourceBadge q={{ source_url: 'https://a.org/x', source_verified: true, generated_by: 'ai' }} />)
    expect(screen.getByText(/found in search/)).toBeInTheDocument()
    rerender(<SourceBadge q={{ source_url: 'https://a.org/x', source_verified: false, generated_by: 'ai' }} />)
    expect(screen.getByText(/not seen in search/)).toBeInTheDocument()
    rerender(<SourceBadge q={{ source_url: null, source_verified: false, generated_by: 'ai' }} />)
    expect(screen.getByText('No source link')).toBeInTheDocument()
  })
  it('does not claim a search result for hand-written questions', () => {
    render(<SourceBadge q={{ source_url: 'https://a.org/x', source_verified: false, generated_by: 'manual' }} />)
    expect(screen.queryByText(/search/)).not.toBeInTheDocument()
  })
})

describe('adminApi', () => {
  afterEach(() => vi.unstubAllGlobals())
  it('sends the bearer token and clears it + signals when the server says 401', async () => {
    localStorage.clear(); setToken('tok')
    const f = vi.fn(async () => ({ ok: false, status: 401, json: async () => ({ error: 'unauthorized', message: 'Please sign in' }) }))
    vi.stubGlobal('fetch', f)
    const lost = vi.fn(); window.addEventListener(AUTH_LOST, lost)
    await expect(adminApi('/meta')).rejects.toThrow('Please sign in')
    expect((f.mock.calls[0] as unknown as [string, RequestInit])[1].headers).toMatchObject({ Authorization: 'Bearer tok' })
    expect(getToken()).toBeNull()
    expect(lost).toHaveBeenCalled()
    window.removeEventListener(AUTH_LOST, lost)
  })
})
