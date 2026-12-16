export interface TopicInfo { slug: string; name: string; icon: string; category_group: string }
export interface QuestionTopic { slug: string; name: string; icon: string; group: string }
export interface LeaderEntry { id: string; name: string; score: number; total_ms: number; rank: number; delta: number | null; moved?: number | null }
export interface PlayerResult { choice: string | null; correct: boolean; ms: number; base: number; bonus: number; points: number; streak_bonus?: number; multiplier?: number; streak?: number }
export interface Award { key: string; title: string; name: string; detail: string }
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
  /** This question's own time (long ones get reading time); falls back to timing.question_ms. */
  question_ms?: number
  answered_count?: number
  player_count?: number
  locked?: string | null
  double?: boolean
  streak?: number
  awards?: Award[]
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

// ---- Solo and Challenge runs ----
export interface RunResult { choice: string | null; correct: boolean; ms: number; points: number; base: number; bonus: number; streak_bonus?: number; multiplier?: number; streak?: number }
export interface RunSummary {
  score: number; correct_count: number; total: number; total_ms: number; timed?: boolean; time_limit_s?: number | null
  answers: { prompt: string; correct_answer: string; choice: string | null; correct: boolean; points: number }[]
}
/** Where a finished daily stands: how many played, the top scores, and (once enough people have played) the percentile. */
export interface DailyResult {
  number: number; date: string; players: number; top: { name: string | null; score: number }[]
  beat_pct: number | null; streak: number | null; next_at: number
}
export interface DailyInfo { date: string; number: number; next_at: number; count: number; players: number; streak: number | null; run: RunView | null }
/** One person's progress through a fixed list of questions. Question-phase views never carry the answer. */
export interface RunView {
  id: number; token: string; kind: 'solo' | 'challenge' | 'daily'; phase: 'question' | 'reveal' | 'finished'
  server_now: number; index: number; total: number; score: number; correct_count: number; question_ms: number
  prompt?: string; options?: string[]; topics?: QuestionTopic[]; difficulty?: number; deadline_at?: number; double?: boolean
  correct?: string; explanation?: string | null; source_url?: string | null; last?: boolean; result?: RunResult
  summary?: RunSummary
  daily?: DailyResult
  // Timed runs: one clock for the whole run, no reveal screen; how the previous answer went comes with the next question.
  timed?: boolean
  previous?: { correct: boolean; choice: string | null; correct_answer: string; points: number }
}

export interface Person { id: number; name: string }
export interface ChallengeRound {
  number: number; status: 'open' | 'done'; deadline_at: string | null; winner_id: number | null
  you_done: boolean; you_started: boolean; they_done: boolean
  your_score: number | null; their_score: number | null; your_correct: number | null; their_correct: number | null; total: number
}
export interface Challenge {
  token: string; status: 'open' | 'active' | 'finished' | 'cancelled' | 'expired'; city_slug: string; format: 'rounds' | 'timed'; time_limit_seconds: number | null
  rounds_total: number; questions_per_round: number; difficulty: string; topic_slugs: string[]; turn_hours: number; wins_needed: number
  creator: Person; opponent: Person | null; winner: Person | null; created_at: string; finished_at: string | null
  you: 'creator' | 'opponent' | null; can_accept: boolean; invited_you?: boolean
  // Players only:
  your_wins?: number; their_wins?: number; invited_email?: string | null; invited_name?: string | null; can_nudge?: boolean; my_turn?: boolean; rounds?: ChallengeRound[]
}
export type ChallengeSummary = Pick<Challenge, 'token' | 'status' | 'city_slug' | 'format' | 'time_limit_seconds' | 'invited_you' | 'invited_name' | 'rounds_total' | 'questions_per_round' | 'creator' | 'opponent' | 'winner' | 'you' | 'your_wins' | 'their_wins' | 'my_turn' | 'created_at' | 'finished_at'>
export interface SoloBest { score: number; correct: number; total: number }
export interface Friend { id: number; name: string }
export interface HistoryRow {
  id: number; kind: 'solo' | 'challenge' | 'daily'; mode: string; detail: string; score: number; correct: number; total: number
  finished_at: string; reviewable: boolean
}
export interface MyGames {
  history?: HistoryRow[]
  invites: ChallengeSummary[]
  challenges: ChallengeSummary[]
  solo: { recent: (SoloBest & { id: number; finished_at: string; timed: boolean; time_limit_s: number | null })[]; best: SoloBest | null; timed_best: Record<string, SoloBest>; played: number }
}
