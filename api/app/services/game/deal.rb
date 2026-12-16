module Game
  # Deals the questions for a game. "Mixed" is a difficulty curve, not a coin flip: about 30% easy, 45% medium and
  # 25% hard, played easy to hard, so the game warms up and the last question (worth double) is the toughest.
  # A pick of one specific difficulty is just random. `avoid` lists questions to leave out while others remain
  # (a rematch won't repeat what the group just played, until the pool runs low).
  module Deal
    MIX = { 1 => 0.30, 2 => 0.45, 3 => 0.25 }.freeze

    module_function

    # Returns Question records. `scope` is already narrowed to the city, topics and difficulty filter.
    def pick(scope, count, mixed:, avoid: [])
      return random(scope, count, avoid) unless mixed
      quotas = quotas(count)
      picked = MIX.keys.flat_map { |level| random(scope.with_difficulty([ level ]), quotas[level], avoid) }
      picked += random(scope.where.not(id: picked.map(&:id)), count - picked.size, avoid) if picked.size < count # a level ran short
      picked.each_with_index.sort_by { |q, i| [ q.difficulty, i ] }.map(&:first)
    end

    # How many of each level, by largest remainder (ties go to medium): 5 -> 2/2/1, 10 -> 3/5/2.
    def quotas(count)
      raw = MIX.transform_values { count * _1 }
      base = raw.transform_values(&:floor)
      (count - base.values.sum).times do
        level = raw.keys.min_by { |l| [ -(raw[l] - base[l]), l == 2 ? 0 : 1, l ] }
        base[level] += 1
        raw[level] = base[level] # spent: its remainder is gone
      end
      base
    end

    def random(scope, n, avoid)
      return [] if n <= 0
      shuffle = Arel.sql("RANDOM()")
      fresh = avoid.empty? ? scope : scope.where.not(id: avoid)
      picked = fresh.order(shuffle).limit(n).to_a
      picked += scope.where(id: avoid).order(shuffle).limit(n - picked.size).to_a if picked.size < n && avoid.any?
      picked
    end
  end
end
