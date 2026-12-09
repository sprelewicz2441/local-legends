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
      when "final" then { leaderboard: leaderboard(state), total: state["questions"].size }
      else {}
      end
    end

    def question_data(state, pid)
      q = state["questions"][state["index"]]
      options = pid ? Shuffler.for_player(q, state["players"][pid]["token"], state["index"]) : q["display_options"]
      { index: state["index"], total: state["questions"].size, prompt: q["prompt"], options: options,
        topics: q["topics"], difficulty: q["difficulty"], deadline_at: state["deadline_at"],
        started_at: state["question_started_at"], answered_count: state["answers"].size,
        player_count: state["players"].size, locked: pid ? state["answers"][pid]&.fetch("choice") : nil }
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
      r && { choice: r["choice"], correct: r["correct"], ms: r["ms"], base: r["base"], bonus: r["bonus"], points: r["points"] }
    end

    def slice(p) = { id: p["id"], name: p["name"], connected: p["connected"], bot: p["bot"] }

    # Highest score first; ties broken by lower total answer time.
    def leaderboard(state)
      ranked = state["players"].values.sort_by { [-_1["score"], _1["total_ms"], _1["name"].downcase] }
      ranked.each_with_index.map do |p, i|
        { id: p["id"], name: p["name"], score: p["score"], total_ms: p["total_ms"], rank: i + 1,
          delta: state["phase"] == "reveal" ? state["results"].dig(p["id"], "points") : nil }
      end
    end
  end
end
