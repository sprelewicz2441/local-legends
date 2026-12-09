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
