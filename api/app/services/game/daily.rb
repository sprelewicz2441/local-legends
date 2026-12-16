module Game
  # The daily challenge: every player in a city gets the same five questions on a given day, once. The day rolls over
  # at midnight Buffalo time. The set is fixed by the first run of the day, so approving new questions mid-day never
  # changes what people are playing.
  module Daily
    ZONE = "America/New_York".freeze
    EPOCH = Date.new(2026, 12, 15) # Daily #1
    MIX = { 1 => 2, 2 => 2, 3 => 1 }.freeze # easy to hard, so the double-points last question is the toughest
    COUNT = MIX.values.sum
    MIN_OTHERS = 10 # "you beat X% of players" only appears once that many other people have played

    module_function

    def today(now = Time.current) = now.in_time_zone(ZONE).to_date
    def number(date) = (date - EPOCH).to_i + 1
    def next_at_ms(date) = ((Time.find_zone!(ZONE).local(date.year, date.month, date.day) + 1.day).to_f * 1000).to_i

    def question_ids(city, date)
      Run.where(city: city, daily_on: date).order(:id).pick(:question_ids) || pick(city, date)
    end

    # Deterministic for a given date and question pool: ordered by a hash of the question id and the date.
    def pick(city, date)
      pool = Question.approved.for_city(city)
      shuffle = Arel.sql("md5(questions.id::text || #{Run.connection.quote(date.iso8601)})")
      ids = MIX.flat_map { |level, n| pool.with_difficulty([ level ]).order(shuffle).limit(n).pluck(:id) }
      ids += pool.where.not(id: ids).order(shuffle).limit(COUNT - ids.size).pluck(:id) if ids.size < COUNT
      ids
    end

    # Consecutive days (ending today or yesterday) with a finished daily.
    def streak(user, city, today)
      days = Run.finished.where(user: user, city: city, kind: "daily").distinct.order(daily_on: :desc).pluck(:daily_on)
      expect = days.first == today ? today : today - 1
      days.take_while { |d| d == expect && (expect -= 1) }.size
    end
  end
end
