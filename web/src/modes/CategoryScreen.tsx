import type { TopicInfo } from '../lib/types'
import { CategoryIcon } from '../ui/CategoryIcon'
import { ConsoleAction, ConsoleScreen, ConsoleTile } from '../ui/console'

/** Pick categories. Choosing none is the same as choosing all. */
export function CategoryScreen({ topics, selected, onChange, onDone }: {
  topics: TopicInfo[]; selected: string[]; onChange: (slugs: string[]) => void; onDone: () => void
}) {
  const all = selected.length === 0 || selected.length >= topics.length
  const toggle = (slug: string) => onChange(selected.includes(slug) ? selected.filter((s) => s !== slug) : [...selected, slug])
  return (
    <ConsoleScreen eyebrow="Setup" title="Categories" onBack={onDone} backLabel="Back" primary={{ label: 'Done', onClick: onDone }}>
      <div className="c-actions">
        <ConsoleAction onClick={() => onChange(topics.map((t) => t.slug))} disabled={selected.length >= topics.length}>Select all</ConsoleAction>
        <ConsoleAction onClick={() => onChange([])} disabled={selected.length === 0}>Clear</ConsoleAction>
        <span className="c-count">{all ? `All ${topics.length}` : `${selected.length} of ${topics.length}`}</span>
      </div>
      <div className="c-tiles" role="group" aria-label="Categories">
        {topics.map((t) => (
          <ConsoleTile key={t.slug} on={selected.includes(t.slug)} onClick={() => toggle(t.slug)}>
            <CategoryIcon name={t.icon} size={28} />{t.name}
          </ConsoleTile>
        ))}
      </div>
    </ConsoleScreen>
  )
}
