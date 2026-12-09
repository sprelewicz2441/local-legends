export interface TopicInfo { slug: string; name: string; icon: string; category_group: string }
export interface QuestionTopic { slug: string; name: string; icon: string; group: string }
export interface LeaderEntry { id: string; name: string; score: number; total_ms: number; rank: number; delta: number | null }
export interface PlayerResult { choice: string | null; correct: boolean; ms: number; base: number; bonus: number; points: number }
export interface Settings { count: number; topics: string[]; difficulty: string }

export type Phase = 'lobby' | 'intro' | 'question' | 'reveal' | 'final'

/** Everything the server may send, by phase. Question-phase views never contain the correct answer. */
export interface View {
  role: 'player' | 'display'
  code: string
  city_slug: string
  phase: Phase
  server_now: number
  settings: Settings
  timing: { intro_ms: number; question_ms: number; reveal_ms: number }
  host_id: string
  me?: { id: string; name: string; score: number; rank: number | null } | null
  is_host?: boolean
  players?: { id: string; name: string; connected: boolean; bot: boolean }[]
  total?: number
  index?: number
  prompt?: string
  options?: string[]
  topics?: QuestionTopic[]
  difficulty?: number
  deadline_at?: number
  answered_count?: number
  player_count?: number
  locked?: string | null
  correct?: string
  explanation?: string | null
  source_url?: string | null
  leaderboard?: LeaderEntry[]
  next_at?: number
  last?: boolean
  result?: PlayerResult | null
  results?: (Partial<PlayerResult> & { id: string; name: string })[]
}

export interface RoomSession { code: string; player_id: string; token: string; name: string; is_host: boolean }
