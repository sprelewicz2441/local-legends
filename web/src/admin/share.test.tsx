import { render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Outlet, Route, Routes } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { SharePage } from './SharePage'
import type { AdminMeta } from './types'

const meta: AdminMeta = { cities: [{ slug: 'buffalo', name: 'Buffalo, NY' }], topics: [], generation_enabled: false, model: 'x' }
const html = '<html><head><meta property="og:title" content="I scored 1,240 on Buffalo trivia. Can you beat it?" /><meta property="og:description" content="7 of 10 right." /><meta property="og:image" content="https://locallegends.fun/og-image.png" /></head></html>'

beforeEach(() => { vi.stubGlobal('fetch', vi.fn(async () => ({ ok: true, text: async () => html }))) })
afterEach(() => vi.unstubAllGlobals())

describe('SharePage', () => {
  it('lists every share message with its link and the real link preview', async () => {
    render(
      <MemoryRouter initialEntries={['/admin/share']}>
        <Routes><Route path="/admin" element={<Outlet context={{ meta }} />}><Route path="share" element={<SharePage />} /></Route></Routes>
      </MemoryRouter>,
    )
    expect(await screen.findByText('Solo: strong game')).toBeInTheDocument()
    for (const t of ['Solo: timed run', 'Party: winner', 'Match win', 'Invite', 'Party join link']) expect(screen.getByText(t)).toBeInTheDocument()
    expect(screen.getAllByText(/🟩/).length).toBeGreaterThan(0)
    await waitFor(() => expect(screen.getAllByText('I scored 1,240 on Buffalo trivia. Can you beat it?').length).toBeGreaterThan(0))
    expect(screen.getByText('share-win')).toBeInTheDocument()
  })
})
