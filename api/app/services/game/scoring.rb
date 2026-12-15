module Game
  # Points = base (by difficulty) + a speed bonus that shrinks linearly to 0 at the deadline
  # + a streak bonus (10 per answer already in a row, capped), and the last question counts double
  # so someone who is behind can still catch up. Timed play has its own, simpler rules (see Run).
  module Scoring
    BASE = { 1 => 100, 2 => 125, 3 => 150 }.freeze
    MAX_BONUS = 50
    BONUS_ENABLED = true
    STREAK_STEP = 10
    STREAK_CAP = 40
    DOUBLE_MIN_QUESTIONS = 5 # shorter games have no double round

    def self.base(difficulty) = BASE.fetch(difficulty, BASE[2])

    def self.bonus(elapsed_ms, limit_ms)
      return 0 unless BONUS_ENABLED
      remaining = 1.0 - (elapsed_ms.to_f / limit_ms)
      (MAX_BONUS * remaining.clamp(0.0, 1.0)).round
    end

    def self.streak_bonus(streak_before) = [ streak_before.to_i * STREAK_STEP, STREAK_CAP ].min

    # Is question `index` (0-based) of `total` the double-points one?
    def self.double?(index, total) = total >= DOUBLE_MIN_QUESTIONS && index + 1 == total

    # => { base:, bonus:, streak_bonus:, multiplier:, points: }
    def self.score(correct:, difficulty:, elapsed_ms:, limit_ms:, streak_before: 0, double: false)
      return { base: 0, bonus: 0, streak_bonus: 0, multiplier: 1, points: 0 } unless correct
      b = base(difficulty)
      bo = bonus(elapsed_ms, limit_ms)
      st = streak_bonus(streak_before)
      m = double ? 2 : 1
      { base: b, bonus: bo, streak_bonus: st, multiplier: m, points: (b + bo + st) * m }
    end
  end
end
