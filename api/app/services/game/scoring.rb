module Game
  # Points = base (by difficulty) + a speed bonus that shrinks linearly to 0 at the deadline.
  # Set BONUS_ENABLED to false to make time a pure tiebreak.
  module Scoring
    BASE = { 1 => 100, 2 => 125, 3 => 150 }.freeze
    MAX_BONUS = 50
    BONUS_ENABLED = true

    def self.base(difficulty) = BASE.fetch(difficulty, BASE[2])

    def self.bonus(elapsed_ms, limit_ms)
      return 0 unless BONUS_ENABLED
      remaining = 1.0 - (elapsed_ms.to_f / limit_ms)
      (MAX_BONUS * remaining.clamp(0.0, 1.0)).round
    end

    # => { base:, bonus:, points: }
    def self.score(correct:, difficulty:, elapsed_ms:, limit_ms:)
      return { base: 0, bonus: 0, points: 0 } unless correct
      b = base(difficulty)
      bo = bonus(elapsed_ms, limit_ms)
      { base: b, bonus: bo, points: b + bo }
    end
  end
end
