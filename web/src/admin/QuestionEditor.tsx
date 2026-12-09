import { useState, type FormEvent } from 'react'
import type { AdminMeta, AdminQuestion } from './types'
import { Button } from '../ui/Button'
import { Chip } from '../ui/Chip'

export type QuestionPatch = Pick<AdminQuestion, 'prompt' | 'correct_answer' | 'wrong_answers' | 'explanation' | 'source_url' | 'difficulty'> & { topic_slugs: string[] }

export function QuestionEditor({ question, topics, onSave, onCancel, error }: {
  question: AdminQuestion
  topics: AdminMeta['topics']
  onSave: (patch: QuestionPatch) => void
  onCancel: () => void
  error?: string
}) {
  const [f, setF] = useState({
    prompt: question.prompt, correct_answer: question.correct_answer, wrong: [...question.wrong_answers],
    explanation: question.explanation ?? '', source_url: question.source_url ?? '', difficulty: question.difficulty, topics: question.topics,
  })
  const submit = (e: FormEvent) => {
    e.preventDefault()
    onSave({ prompt: f.prompt, correct_answer: f.correct_answer, wrong_answers: f.wrong, explanation: f.explanation || null,
      source_url: f.source_url || null, difficulty: f.difficulty, topic_slugs: f.topics })
  }
  const toggle = (s: string) => setF((x) => ({ ...x, topics: x.topics.includes(s) ? x.topics.filter((t) => t !== s) : [...x.topics, s] }))

  return (
    <form className="stack editor" onSubmit={submit} onKeyDown={(e) => { if (e.key === 'Escape') onCancel() }}>
      <label className="stack">Question<textarea className="input area" autoFocus value={f.prompt} onChange={(e) => setF({ ...f, prompt: e.target.value })} /></label>
      <label className="stack">Correct answer<input className="input" value={f.correct_answer} onChange={(e) => setF({ ...f, correct_answer: e.target.value })} /></label>
      {f.wrong.map((w, i) => (
        <label className="stack" key={i}>Wrong answer {i + 1}
          <input className="input" value={w} onChange={(e) => setF({ ...f, wrong: f.wrong.map((x, j) => (j === i ? e.target.value : x)) })} />
        </label>
      ))}
      <label className="stack">Explanation<input className="input" value={f.explanation} onChange={(e) => setF({ ...f, explanation: e.target.value })} /></label>
      <label className="stack">Source link<input className="input" type="url" placeholder="https://" value={f.source_url} onChange={(e) => setF({ ...f, source_url: e.target.value })} /></label>
      <div className="wrap" role="group" aria-label="Difficulty">
        {([1, 2, 3] as const).map((d) => <Chip key={d} on={f.difficulty === d} onClick={() => setF({ ...f, difficulty: d })}>{['Easy', 'Medium', 'Hard'][d - 1]}</Chip>)}
      </div>
      <div className="wrap" role="group" aria-label="Topics">
        {topics.map((t) => <Chip key={t.slug} on={f.topics.includes(t.slug)} onClick={() => toggle(t.slug)}>{t.name}</Chip>)}
      </div>
      <p className="err" role="alert">{error}</p>
      <div className="wrap"><Button type="submit">Save</Button><Button type="button" variant="alt" onClick={onCancel}>Cancel (Esc)</Button></div>
    </form>
  )
}
