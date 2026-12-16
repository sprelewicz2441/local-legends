module Game
  # Builds what each client is allowed to see. The correct answer only appears in
  # reveal/final views; question views carry options only.
  module View
    module_function

    def for_player(state, player_id)
      base(state).merge(role: "player", me: me(state, player_id), is_host: state["host_id"] == player_id)
        .merge(phase_data(state, player_id))
    end

    def for_display(state)
      base(state).merge(role: "display").merge(phase_data(state, nil))
    end

    def base(state)
      { code: state["code"], city_slug: state["city_slug"], phase: state["phase"], server_now: Clock.now_ms,
        settings: state["settings"], timing: state["timing"], host_id: state["host_id"] }
    end

    def me(state, pid)
      p = state["players"][pid] or return nil
      { id: p["id"], name: p["name"], score: p["score"], rank: leaderboard(state).find { _1[:id] == pid }&.dig(:rank) }
    end

    def phase_data(state, pid)
      case state["phase"]
      when "lobby" then { players: state["players"].values.map { slice(_1) } }
      when "intro" then { total: state["questions"].size }
      when "question" then question_data(state, pid)
      when "reveal" then reveal_data(state, pid)
      when "final" then { leaderboard: leaderboard(state), total: state["questions"].size, awards: awards(state) }
      else {}
      end
    end

    def question_data(state, pid)
      q = state["questions"][state["index"]]
      options = pid ? Shuffler.for_player(q, state["players"][pid]["token"], state["index"]) : q["display_options"]
      { index: state["index"], total: state["questions"].size, prompt: q["prompt"], options: options,
        topics: q["topics"], difficulty: q["difficulty"], deadline_at: state["deadline_at"],
        question_ms: state["deadline_at"] - state["question_started_at"],
        started_at: state["question_started_at"], answered_count: state["answers"].size,
        player_count: state["players"].size, double: Scoring.double?(state["index"], state["questions"].size),
        streak: pid ? state["players"][pid]["streak"].to_i : 0, locked: pid ? state["answers"][pid]&.fetch("choice") : nil }
    end

    def reveal_data(state, pid)
      q = state["questions"][state["index"]]
      options = pid ? Shuffler.for_player(q, state["players"][pid]["token"], state["index"]) : q["display_options"]
      data = { index: state["index"], total: state["questions"].size, prompt: q["prompt"], correct: q["correct"], options: options,
               explanation: q["explanation"], source_url: q["source_url"],
               topics: q["topics"], leaderboard: leaderboard(state), next_at: state["phase_ends_at"],
               last: state["index"] + 1 >= state["questions"].size }
      if pid
        data[:result] = result(state["results"][pid])
      else
        data[:results] = state["players"].values.map { |p| slice(p).merge(result(state["results"][p["id"]]) || {}) }
      end
      data
    end

    def result(r)
      r && { choice: r["choice"], correct: r["correct"], ms: r["ms"], base: r["base"], bonus: r["bonus"], points: r["points"],
           streak_bonus: r["streak_bonus"].to_i, multiplier: r["multiplier"] || 1, streak: r["streak"].to_i }
    end

    def slice(p) = { id: p["id"], name: p["name"], connected: p["connected"], bot: p["bot"] }

    # Highest score first; ties broken by lower total answer time.
    # During a reveal each entry also says how many places it moved with this question (+ = up).
    def leaderboard(state)
      reveal = state["phase"] == "reveal"
      ranked = state["players"].values.sort_by { [-_1["score"], _1["total_ms"], _1["name"].downcase] }
      before = reveal ? previous_ranks(state) : {}
      ranked.each_with_index.map do |p, i|
        { id: p["id"], name: p["name"], score: p["score"], total_ms: p["total_ms"], rank: i + 1,
          delta: reveal ? state["results"].dig(p["id"], "points") : nil,
          moved: reveal && before[p["id"]] ? before[p["id"]] - (i + 1) : nil }
      end
    end

    # Rank each player held before the current question was scored (their score minus its points).
    def previous_ranks(state)
      players = state["players"].values
      return {} if state["index"].to_i.zero?
      sorted = players.sort_by { [-(_1["score"] - state["results"].dig(_1["id"], "points").to_i), _1["name"].downcase] }
      sorted.each_with_index.to_h { |p, i| [ p["id"], i + 1 ] }
    end

    # A few light "superlatives" for the final screen. Only awarded when they mean something.
    def awards(state)
      players = state["players"].values
      total = state["questions"].size
      out = []
      top = players.max_by { [_1["correct"].to_i, -_1["total_ms"].to_i] }
      out << { key: "sharpshooter", title: "Sharpshooter", name: top["name"], detail: "#{top["correct"]} of #{total} right" } if top && top["correct"].to_i.positive?
      run = players.max_by { _1["best_streak"].to_i }
      out << { key: "streak", title: "On fire", name: run["name"], detail: "#{run["best_streak"]} in a row" } if run && run["best_streak"].to_i >= 3
      fast = players.select { _1["correct"].to_i >= (total / 2.0).ceil && _1["answered"].to_i.positive? }
                    .min_by { _1["total_ms"].to_f / _1["answered"] }
      out << { key: "fast", title: "Quick draw", name: fast["name"], detail: "#{(fast["total_ms"].to_f / fast["answered"] / 1000).round(1)}s per answer" } if fast
      out
    end
  end
end
