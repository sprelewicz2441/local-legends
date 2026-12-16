module Metrics
  # Mirrors Solo runs and Challenge matches into game_sessions / game_players, so the admin Metrics page covers every
  # mode with the same numbers (location, source, device, scores, winner). Never raises.
  module RunRecorder
    module_function

    VISITOR_KEYS = %w[geo_country geo_region geo_city timezone from_buffalo source referrer_host device].freeze

    def finished(run)
      return unless %w[solo daily].include?(run.kind)
      session = GameSession.create!(
        { city: run.city, code: run.kind.upcase, mode: run.kind, status: "finished", settings: run.settings, started_at: run.created_at,
          finished_at: run.finished_at, question_count: run.timed? ? run.answers.size : run.total, human_count: 1, top_score: run.score, avg_score: run.score,
          accuracy: run.answers.any? ? (run.correct_count.to_f / (run.timed? ? run.answers.size : run.total)).round(3) : nil }.merge(visitor_attrs(run.visitor))
      )
      GamePlayer.create!({ game_session: session, player_id: "run#{run.id}", name: run.user&.display_name || "Guest", host: true, score: run.score, rank: 1,
                           correct_count: run.correct_count, answered_count: run.answers.size, total_ms: run.total_ms }.merge(visitor_attrs(run.visitor)))
      run.update_columns(game_session_id: session.id)
    rescue StandardError => e
      log("solo", e)
    end

    def challenge_created(challenge)
      session = GameSession.create!(
        { city: challenge.city, code: challenge.token.first(8), mode: "challenge", status: "lobby",
          settings: challenge.settings.merge("rounds_total" => challenge.rounds_total), human_count: 1,
          question_count: challenge.timed? ? 0 : challenge.rounds_total * challenge.questions_per_round }.merge(visitor_attrs(challenge.creator_visitor))
      )
      add_player(session, challenge.creator, challenge.creator_visitor, host: true)
      challenge.update_columns(game_session_id: session.id)
    rescue StandardError => e
      log("challenge_created", e)
    end

    def challenge_accepted(challenge)
      session = GameSession.find_by(id: challenge.game_session_id) or return
      session.update!(status: "in_progress", started_at: challenge.accepted_at, human_count: 2)
      add_player(session, challenge.opponent, challenge.opponent_visitor)
    rescue StandardError => e
      log("challenge_accepted", e)
    end

    def challenge_finished(challenge)
      session = GameSession.find_by(id: challenge.game_session_id) or return
      runs = Run.finished.where(challenge_round_id: challenge.rounds.select(:id))
      by_user = runs.group_by(&:user_id)
      totals = [challenge.creator, challenge.opponent].compact.map do |u|
        rs = by_user[u.id] || []
        { user: u, score: rs.sum(&:score), correct: rs.sum(&:correct_count), answered: rs.sum { _1.answers.size }, ms: rs.sum(&:total_ms) }
      end
      ranked = totals.sort_by { [-_1[:score], _1[:ms]] }
      ranked.each_with_index do |t, i|
        GamePlayer.where(game_session_id: session.id, player_id: "user#{t[:user].id}").update_all(
          score: t[:score], rank: i + 1, correct_count: t[:correct], answered_count: t[:answered], total_ms: t[:ms],
          winner: challenge.winner_id == t[:user].id
        )
      end
      answered = totals.sum { _1[:answered] }
      session.update!(
        status: "finished", finished_at: challenge.finished_at, top_score: ranked.first&.dig(:score), avg_score: totals.empty? ? nil : (totals.sum { _1[:score] }.to_f / totals.size).round(1),
        accuracy: answered.positive? ? (totals.sum { _1[:correct] }.to_f / answered).round(3) : nil,
        winner_name: challenge.winner&.display_name, winner_score: challenge.winner ? [challenge.creator_wins, challenge.opponent_wins].max : nil,
        tied: challenge.winner.nil?, question_count: runs.sum { _1.answers.size } / [totals.size, 1].max
      )
    rescue StandardError => e
      log("challenge_finished", e)
    end

    def add_player(session, user, visitor, host: false)
      GamePlayer.create!({ game_session: session, player_id: "user#{user.id}", name: user.display_name, host: host }.merge(visitor_attrs(visitor)))
    end

    def visitor_attrs(visitor) = (visitor || {}).to_h.stringify_keys.slice(*VISITOR_KEYS).symbolize_keys

    def log(what, error) = Rails.logger.error("[Metrics::RunRecorder##{what}] #{error.class}: #{error.message}")
  end
end
