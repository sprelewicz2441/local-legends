/** What a right answer earned: base, then speed, streak and double-points extras as they apply. */
export function ScorePop({ base, bonus, streakBonus = 0, multiplier = 1, streak = 0 }: {
  base: number; bonus: number; streakBonus?: number; multiplier?: number; streak?: number
}) {
  return (
    <div className="pop-wrap">
      <div className="pop" role="status">
        +{base}
        {bonus > 0 && <span className="bonus"> +{bonus} SPEED</span>}
        {streakBonus > 0 && <span className="streak"> +{streakBonus} STREAK</span>}
        {multiplier > 1 && <span className="x2"> ×{multiplier}</span>}
      </div>
      {streak >= 2 && <div className="flame">🔥 {streak} in a row</div>}
    </div>
  )
}

/** Shown above the last question: it is worth double, so anyone can still win. */
export function DoubleBanner() {
  return <div className="double-banner" role="note">Final question · worth double</div>
}
