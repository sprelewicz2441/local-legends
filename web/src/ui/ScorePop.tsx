export function ScorePop({ base, bonus }: { base: number; bonus: number }) {
  return (
    <div className="pop" role="status">
      +{base}{bonus > 0 && <span className="bonus"> +{bonus} SPEED</span>}
    </div>
  )
}
