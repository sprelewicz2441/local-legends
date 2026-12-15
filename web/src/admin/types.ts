export interface AdminQuestion {
  id: number
  city_slug: string
  prompt: string
  correct_answer: string
  wrong_answers: string[]
  explanation: string | null
  source_url: string | null
  source_verified: boolean
  status: 'draft' | 'approved' | 'rejected'
  difficulty: 1 | 2 | 3
  generated_by: string
  batch_id: number | null
  topics: string[]
  times_served: number
  percent_correct: number | null
  avg_answer_ms: number | null
  flags: string[]
  reviewed_at: string | null
}

export interface QuestionList {
  questions: AdminQuestion[]
  total: number
  page: number
  per_page: number
  counts: Record<string, number>
}

export interface Batch {
  id: number
  city_slug: string
  topic_slugs: string[]
  requested_count: number
  difficulty: string | null
  model: string
  status: 'running' | 'done' | 'failed'
  error: string | null
  created_count: number
  skipped_count: number
  notes: string | null
  draft_count: number
  created_at: string
}

export interface AdminMeta {
  cities: { slug: string; name: string }[]
  topics: { slug: string; name: string; icon: string; category_group: string }[]
  generation_enabled: boolean
  model: string
}

export const DIFFICULTY_LABEL: Record<number, string> = { 1: 'Easy', 2: 'Medium', 3: 'Hard' }

export interface Ranked { label: string; count: number }
export interface Breakdown { top: Ranked[]; unknown: number }
export interface MetricsGame {
  format: string; time_limit_s: number | null; difficulty: string
  id: number; city: string; code: string; mode: string; status: 'lobby' | 'in_progress' | 'finished'; created_at: string
  duration_s: number | null; players: number; bots: number; questions: number; top_score: number | null; avg_score: number | null
  winner: string | null; winner_score: number | null; tied: boolean; accuracy: number | null
  country: string | null; region: string | null; city_name: string | null; timezone: string | null
  from_buffalo: boolean; source: string | null; device: string | null
}
export interface Metrics {
  range: { days: number | null; since: string | null; zone: string; city: string | null; mode: string | null }
  totals: {
    games_created: number; games_started: number; games_finished: number; completion_rate: number | null; start_rate: number | null
    players: number; avg_players_per_game: number | null; avg_score: number | null; avg_top_score: number | null
    avg_accuracy: number | null; avg_duration_s: number | null; from_buffalo_players: number; from_buffalo_pct: number | null
  }
  daily: { date: string; games: number; finished: number; players: number }[]
  hours: number[]
  weekdays: number[]
  countries: Breakdown; regions: Breakdown; cities: Breakdown; timezones: Breakdown
  sources: Breakdown; referrers: Breakdown; devices: Breakdown; modes: Breakdown
  formats: Breakdown; time_limits: Breakdown; difficulties: Breakdown
  origin: { from_buffalo: number; elsewhere: number }
  recent_games: MetricsGame[]
}
