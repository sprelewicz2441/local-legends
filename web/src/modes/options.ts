import type { Option } from '../ui/console'
import type { TopicInfo } from '../lib/types'

export const DIFFICULTY_OPTIONS: Option<string>[] = [
  { value: 'mixed', label: 'Mixed' }, { value: 'easy', label: 'Easy' }, { value: 'medium', label: 'Medium' }, { value: 'hard', label: 'Hard' },
]

export type Format = 'rounds' | 'timed'
export const TIME_SECONDS = [60, 90, 120, 180, 300]

/** 90 → "1:30" */
export function fmtTime(seconds: number): string {
  const m = Math.floor(seconds / 60), s = seconds % 60
  return `${m}:${String(s).padStart(2, '0')}`
}
export const TIME_OPTIONS: Option<number>[] = TIME_SECONDS.map((s) => ({ value: s, label: fmtTime(s) }))

export const FORMAT_OPTIONS: Option<Format>[] = [{ value: 'rounds', label: 'Rounds' }, { value: 'timed', label: 'Timed' }]
export const FORMAT_HINT = 'Rounds: a set number of questions. Timed: answer as many as you can before the clock runs out. Wrong answers cost nothing.'

/** What the Categories row shows. An empty pick means "all", same as picking everything. */
export function categorySummary(topics: TopicInfo[], selected: string[]): string {
  if (selected.length === 0 || selected.length >= topics.length) return 'All'
  if (selected.length <= 2) return selected.map((s) => topics.find((t) => t.slug === s)?.name ?? s).join(', ')
  return `${selected.length} of ${topics.length}`
}

export type InviteMethod = 'text' | 'share' | 'copy' | 'email'
