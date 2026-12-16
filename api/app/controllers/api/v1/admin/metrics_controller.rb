module Api
  module V1
    module Admin
      # GET /admin/metrics?days=30&city=buffalo&mode=solo   (days: 7, 30, 90 or "all"; mode: party, solo, daily or challenge)
      # Everything the Metrics page shows, in one response. Days are bucketed in Buffalo time.
      class MetricsController < BaseController
        ZONE = "America/New_York".freeze
        RANGES = [7, 30, 90].freeze
        TOP = 10
        # Party games are stored as "classic"; the page and the filter call them "party".
        MODE_FILTER = { "party" => "classic", "solo" => "solo", "challenge" => "challenge", "daily" => "daily" }.freeze
        # created_at is a plain UTC timestamp: say so first, then convert to Buffalo time.
        LOCAL = "((game_sessions.created_at AT TIME ZONE 'UTC') AT TIME ZONE '#{ZONE}')".freeze

        def show
          days = RANGES.include?(params[:days].to_i) ? params[:days].to_i : nil
          since = days ? Time.find_zone!(ZONE).now.beginning_of_day - (days - 1).days : nil
          city = City.find_by(slug: params[:city]) if params[:city].present?

          games = GameSession.since(since)
          games = games.where(city_id: city.id) if city
          all_modes = games # the Game mode chart keeps showing every mode, so you can see what the filter leaves out
          games = games.where(mode: MODE_FILTER[params[:mode]]) if MODE_FILTER.key?(params[:mode])
          players = GamePlayer.humans.where(game_session_id: games.select(:id))

          render json: {
            range: { days: days, since: since, zone: ZONE, city: city&.slug, mode: MODE_FILTER.key?(params[:mode]) ? params[:mode] : nil },
            totals: totals(games, players),
            daily: daily(games, players, since, days),
            hours: histogram(games, "EXTRACT(HOUR FROM #{LOCAL})::int", 24),
            weekdays: histogram(games, "EXTRACT(DOW FROM #{LOCAL})::int", 7),
            countries: top(players, :geo_country), regions: top(players, :geo_region), cities: top(players, :geo_city),
            timezones: top(players, :timezone),
            sources: top(players, :source), referrers: top(players, :referrer_host),
            devices: top(players, :device), modes: modes(all_modes),
            formats: setting_counts(games, "COALESCE(game_sessions.settings->>'format', 'rounds')"),
            time_limits: time_limits(games),
            difficulties: setting_counts(games, "COALESCE(game_sessions.settings->>'difficulty', 'mixed')"),
            origin: { from_buffalo: players.where(from_buffalo: true).count, elsewhere: players.where(from_buffalo: false).count },
            recent_games: recent(games)
          }
        end

        private

        def totals(games, players)
          created = games.count
          started = games.started.count
          finished = games.finished.count
          human_total = players.count
          {
            games_created: created, games_started: started, games_finished: finished,
            completion_rate: started.positive? ? (finished.to_f / started).round(3) : nil, # of games that started
            start_rate: created.positive? ? (started.to_f / created).round(3) : nil,       # of rooms that got going
            players: human_total,
            avg_players_per_game: games.finished.average(:human_count)&.to_f&.round(1),
            avg_score: players.joins(:game_session).merge(GameSession.finished).average(:score)&.to_f&.round(0),
            avg_top_score: games.finished.average(:top_score)&.to_f&.round(0),
            avg_accuracy: games.finished.average(:accuracy)&.to_f&.round(3),
            avg_duration_s: games.finished.where.not(started_at: nil).average("EXTRACT(EPOCH FROM (finished_at - started_at))")&.to_f&.round(0),
            from_buffalo_players: players.where(from_buffalo: true).count,
            from_buffalo_pct: human_total.positive? ? (players.where(from_buffalo: true).count.to_f / human_total).round(3) : nil
          }
        end

        # One row per day (zeros filled in) so the chart has no gaps.
        def daily(games, players, since, days)
          day = "#{LOCAL}::date"
          g = games.group(Arel.sql(day)).count
          g_finished = games.finished.group(Arel.sql(day)).count
          p = players.joins(:game_session).group(Arel.sql(day)).count
          first = days ? since.to_date : (g.keys + p.keys).min
          return [] unless first
          last = Time.find_zone!(ZONE).today
          (first..last).map { |d| { date: d.iso8601, games: g[d].to_i, finished: g_finished[d].to_i, players: p[d].to_i } }
        end

        def histogram(games, expr, size)
          counts = games.group(Arel.sql(expr)).count
          Array.new(size) { |i| counts[i].to_i }
        end

        def top(scope, column)
          counts = scope.where.not(column => [nil, ""]).group(column).order(Arel.sql("count(*) DESC"), column).limit(TOP).count
          unknown = scope.where(column => [nil, ""]).count
          { top: counts.map { |label, n| { label: label, count: n } }, unknown: unknown }
        end

        # Party games are stored as "classic" (the party variant); show them as "party" beside solo and challenge.
        def modes(games)
          result = top(games, :mode)
          result.merge(top: result[:top].map { |r| r[:label] == "classic" ? r.merge(label: "party") : r })
        end

        # Breakdown of a value kept inside the games' settings (format, difficulty). Every game has one, so none are unknown.
        def setting_counts(games, expr)
          counts = games.group(Arel.sql(expr)).order(Arel.sql("count(*) DESC"), Arel.sql(expr)).limit(TOP).count
          { top: counts.map { |label, n| { label: label, count: n } }, unknown: 0 }
        end

        # Timed games only: how long people choose to play, shortest first.
        def time_limits(games)
          timed = games.where("game_sessions.settings->>'format' = 'timed'")
          counts = timed.group(Arel.sql("(game_sessions.settings->>'time_limit_s')::int")).count.sort_by { |secs, _| secs.to_i }
          { top: counts.map { |secs, n| { label: "#{secs} s", count: n } }, unknown: 0 }
        end

        def recent(games)
          games.includes(:city).order(created_at: :desc).limit(50).map do |g|
            { id: g.id, city: g.city.slug, code: g.code, mode: g.mode == "classic" ? "party" : g.mode, status: g.status, created_at: g.created_at,
              format: g.settings.to_h["format"] || "rounds", time_limit_s: g.settings.to_h["time_limit_s"], difficulty: g.settings.to_h["difficulty"] || "mixed",
              duration_s: g.duration_seconds, players: g.human_count, bots: g.bot_count, questions: g.question_count,
              top_score: g.top_score, avg_score: g.avg_score, winner: g.winner_name, winner_score: g.winner_score, tied: g.tied,
              accuracy: g.accuracy, country: g.geo_country, region: g.geo_region, city_name: g.geo_city, timezone: g.timezone,
              from_buffalo: g.from_buffalo, source: g.source, device: g.device }
          end
        end
      end
    end
  end
end
