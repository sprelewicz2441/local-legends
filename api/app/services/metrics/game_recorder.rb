module Metrics
  # Writes a permanent record of each game to Postgres as it moves through its life.
  # Every public method swallows its own errors: metrics must never be able to break a game.
  module GameRecorder
    module_function

    # Returns the new GameSession id (stored in the room state), or nil if it couldn't be recorded.
    def created(state, host, visitor)
      city = City.find_by(slug: state["city_slug"]) or return nil
      session = GameSession.create!(
        { city: city, code: state["code"], mode: state.dig("settings", "mode") || "classic",
          settings: state["settings"] || {}, human_count: 1 }.merge(visitor.to_h)
      )
      add_player(session.id, host, visitor, host: true)
      session.id
    rescue StandardError => e
      log("created", e)
      nil
    end

    def joined(session_id, player, visitor)
      return if session_id.blank?
      add_player(session_id, player, visitor)
      GameSession.where(id: session_id).update_all(human_count: GamePlayer.where(game_session_id: session_id, bot: false).count)
    rescue StandardError => e
      log("joined", e)
    end

    def started(state, now: Time.current)
      session = GameSession.find_by(id: state["session_id"]) or return
      players = state["players"].values
      session.update!(status: "in_progress", started_at: now, question_count: state["questions"].size,
                      human_count: players.count { !_1["bot"] }, bot_count: players.count { _1["bot"] })
    rescue StandardError => e
      log("started", e)
    end

    # Final scores, ranks, winner. Safe to call twice (it just rewrites the same numbers).
    def finished(state, now: Time.current)
      session = GameSession.find_by(id: state["session_id"]) or return
      ranked = Game::View.leaderboard(state)
      players = state["players"]
      humans = ranked.reject { players[_1[:id]]["bot"] }
      winners = winners_for(session.mode, ranked, humans)
      answered = humans.sum { players[_1[:id]]["answered"].to_i }
      correct = humans.sum { players[_1[:id]]["correct"].to_i }
      GameSession.transaction do
        ranked.each do |row|
          p = players[row[:id]]
          GamePlayer.where(game_session_id: session.id, player_id: p["id"]).update_all(
            score: p["score"], rank: row[:rank], total_ms: p["total_ms"], correct_count: p["correct"].to_i,
            answered_count: p["answered"].to_i, winner: winners.any? { _1[:id] == p["id"] }, updated_at: now
          )
        end
        scores = humans.map { _1[:score] }
        session.update!(
          status: "finished", finished_at: now, bot_count: ranked.size - humans.size, human_count: humans.size,
          top_score: scores.max, avg_score: scores.empty? ? nil : (scores.sum.to_f / scores.size).round(1),
          accuracy: answered.positive? ? (correct.to_f / answered).round(3) : nil,
          winner_name: winners.map { _1[:name] }.join(" & ").presence, winner_score: winners.first&.dig(:score), tied: winners.size > 1
        )
      end
    rescue StandardError => e
      log("finished", e)
    end

    # Who won. Only "classic" (highest score among the people playing, bots ignored unless alone) exists today;
    # new modes (teams, etc.) add a branch here and nothing else has to change.
    def winners_for(_mode, ranked, humans)
      pool = humans.presence || ranked
      return [] if pool.empty?
      top = pool.first # leaderboard is already sorted by score, then total answer time
      pool.select { _1[:score] == top[:score] && _1[:total_ms] == top[:total_ms] }
    end

    def add_player(session_id, player, visitor, host: false)
      GamePlayer.create_with(
        { name: player["name"], host: host, bot: player["bot"] || false }.merge(visitor.to_h)
      ).find_or_create_by!(game_session_id: session_id, player_id: player["id"])
    end

    def log(what, error)
      Rails.logger.error("[Metrics::GameRecorder##{what}] #{error.class}: #{error.message}")
    end
  end
end
