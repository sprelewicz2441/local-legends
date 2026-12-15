import { render, screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { MetricsPage } from './MetricsPage'
import type { Metrics } from './types'

const empty = { top: [], unknown: 0 }
const metrics: Metrics = {
  range: { days: 30, since: '2026-11-15T05:00:00Z', zone: 'America/New_York', city: null, mode: null },
  totals: { games_created: 12, games_started: 10, games_finished: 8, completion_rate: 0.8, start_rate: 0.833, players: 40, avg_players_per_game: 4.5,
    avg_score: 820, avg_top_score: 1400, avg_accuracy: 0.62, avg_duration_s: 305, from_buffalo_players: 30, from_buffalo_pct: 0.75 },
  daily: [{ date: '2026-12-13', games: 5, finished: 4, players: 20 }, { date: '2026-12-14', games: 7, finished: 4, players: 20 }],
  hours: Array.from({ length: 24 }, (_, h) => (h === 20 ? 6 : 0)), weekdays: [0, 0, 0, 0, 0, 5, 7],
  countries: { top: [{ label: 'US', count: 35 }, { label: 'CA', count: 5 }], unknown: 0 }, regions: empty, cities: { top: [{ label: 'Buffalo', count: 30 }], unknown: 10 },
  timezones: empty, sources: { top: [{ label: 'bills-site', count: 9 }], unknown: 31 }, referrers: empty, devices: empty, modes: { top: [{ label: 'party', count: 12 }], unknown: 0 },
  formats: { top: [{ label: 'rounds', count: 9 }, { label: 'timed', count: 3 }], unknown: 0 }, time_limits: { top: [{ label: '90 s', count: 3 }], unknown: 0 }, difficulties: { top: [{ label: 'mixed', count: 12 }], unknown: 0 },
  origin: { from_buffalo: 30, elsewhere: 10 },
  recent_games: [{ format: 'timed', time_limit_s: 90, difficulty: 'mixed', id: 1, city: 'buffalo', code: 'ABCD', mode: 'solo', status: 'finished', created_at: '2026-12-14T01:30:00Z', duration_s: 305, players: 5, bots: 0,
    questions: 10, top_score: 1500, avg_score: 800, winner: 'Maria', winner_score: 1500, tied: false, accuracy: 0.6, country: 'US', region: 'NY', city_name: 'Buffalo',
    timezone: 'America/New_York', from_buffalo: true, source: 'bills-site', device: 'mobile' }],
}

let urls: string[]
beforeEach(() => {
  urls = []
  vi.stubGlobal('fetch', vi.fn(async (url: string) => { urls.push(url); return { ok: true, status: 200, json: async () => metrics } }))
})
afterEach(() => vi.unstubAllGlobals())

describe('MetricsPage', () => {
  it('shows the headline numbers, breakdowns and the recent games table', async () => {
    render(<MetricsPage />)
    expect(await screen.findByText('Games created')).toBeInTheDocument()
    expect(screen.getByText('75%')).toBeInTheDocument() // from Buffalo
    expect(screen.getAllByText('5m 05s')).toHaveLength(2) // stat card + the game row
    expect(screen.getByText('+ 31 unknown')).toBeInTheDocument()
    const row = screen.getAllByRole('row').find((r) => r.textContent?.includes('Maria'))!
    expect(within(row).getByText('Buffalo')).toBeInTheDocument()
    expect(within(row).getByText(/Buffalo, NY, US/)).toBeInTheDocument()
    expect(within(row).getByText('bills-site')).toBeInTheDocument()
    expect(within(row).getByText('1,500')).toBeInTheDocument()
    expect(urls[0]).toContain('/api/v1/admin/metrics?days=30')
    expect(within(row).getByText('solo · timed 90s')).toBeInTheDocument()
    expect(screen.getByText('Format (rounds or timed)')).toBeInTheDocument()
    expect(screen.getByText('90 s')).toBeInTheDocument()
  })

  it('filters the whole page by game mode', async () => {
    render(<MetricsPage />)
    await screen.findByText('Games created')
    await userEvent.selectOptions(screen.getByLabelText('Game mode'), 'solo')
    await waitFor(() => expect(urls.at(-1)).toContain('mode=solo'))
  })

  it('reloads when the date range changes', async () => {
    render(<MetricsPage />)
    await screen.findByText('Games created')
    await userEvent.selectOptions(screen.getByLabelText('Date range'), 'all')
    await waitFor(() => expect(urls.at(-1)).toContain('days=all'))
  })

  it('says so when there are no games', async () => {
    metrics.recent_games = []
    render(<MetricsPage />)
    expect(await screen.findByText('No games in this range.')).toBeInTheDocument()
  })
})
