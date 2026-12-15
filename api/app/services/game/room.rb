module Game
  # The party-game state machine. Phases: lobby -> intro -> question -> reveal -> (question ...) -> final.
  # All state lives in Redis (Game::Store). The server owns the clock: every transition is decided
  # from timestamps stored in the state, and `now` can be injected so tests control time.
  class Room
    CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".chars.freeze # no 0/O/1/I
    MAX_PLAYERS = 30
    DEFAULT_TIMING = { "intro_ms" => 3_000, "question_ms" => 10_000, "reveal_ms" => 8_000 }.freeze
    MODES = %w[classic].freeze # more (teams, etc.) later; Metrics::GameRecorder.winners_for decides who wins each
    DIFFICULTY_LEVELS = { "easy" => [1], "medium" => [2], "hard" => [3], "mixed" => nil }.freeze
    BOT_NAMES = %w[Ripley Moxie Turbo Pixel Nova Blitz Echo Rogue Zephyr Comet Vortex Juno Kestrel Onyx Sprocket Tango].freeze

    attr_reader :code

    def self.create!(city_slug:, host_name:, settings: {}, timing: {}, visitor: {}, now: Clock.now_ms)
      City.active.find_by(slug: city_slug) or raise Error.new(:city_not_found, "City not found")
      host = new_player(NameFilter.clean!(host_name))
      state = {
        "city_slug" => city_slug, "host_id" => host["id"], "phase" => "lobby", "created_at" => now,
        "settings" => sanitize_settings(settings),
        "timing" => DEFAULT_TIMING.merge(timing.to_h.stringify_keys.slice(*DEFAULT_TIMING.keys).transform_values(&:to_i)),
        "players" => { host["id"] => host }, "questions" => [], "index" => -1,
        "phase_ends_at" => nil, "question_started_at" => nil, "deadline_at" => nil, "answers" => {}, "results" => {}
      }
      code = nil
      10.times do
        code = Array.new(4) { CODE_ALPHABET.sample }.join
        break if Store.create(code, state.merge("code" => code))
        code = nil
      end
      raise Error.new(:busy, "Could not allocate a room code") unless code
      room = new(code)
      session_id = Metrics::GameRecorder.created(room.state, host, visitor)
      Store.update(code) { _1["session_id"] = session_id } if session_id
      [room, host]
    end

    def self.find(code, city_slug: nil)
      room = new(code.to_s.upcase.strip)
      s = room.state
      raise Error.new(:room_not_found, "Room not found") if s.nil? || (city_slug && s["city_slug"] != city_slug)
      room
    end

    def self.new_player(name, bot: false, accuracy: nil)
      { "id" => SecureRandom.hex(4), "name" => name, "token" => SecureRandom.hex(16), "score" => 0,
        "total_ms" => 0, "correct" => 0, "answered" => 0, "connected" => bot, "bot" => bot, "bot_accuracy" => accuracy }
    end

    def self.sanitize_settings(raw)
      raw = raw.to_h.stringify_keys
      difficulty = raw["difficulty"].to_s
      {
        "mode" => MODES.include?(raw["mode"].to_s) ? raw["mode"].to_s : "classic",
        "count" => (raw["count"].presence || 10).to_i.clamp(1, 30),
        "topics" => Array(raw["topics"]).map(&:to_s) & Topic.pluck(:slug),
        "difficulty" => DIFFICULTY_LEVELS.key?(difficulty) ? difficulty : "mixed"
      }
    end

    def initialize(code) = @code = code
    def state = Store.load(code)

    # Finds the player for a token, or nil.
    def player_for(token)
      return nil if token.blank?
      state["players"].values.find { ActiveSupport::SecurityUtils.secure_compare(_1["token"], token.to_s) }
    end

    # New name -> new player (lobby only). Same name (any case) -> same player, score kept.
    def join!(raw_name, visitor: {})
      name = NameFilter.clean!(raw_name)
      player = nil
      created = false
      session_id = nil
      Store.update(code) do |s|
        existing = s["players"].values.find { _1["name"].casecmp?(name) && !_1["bot"] }
        if existing
          player = existing
        else
          raise Error.new(:game_started, "This game has already started") unless s["phase"] == "lobby"
          raise Error.new(:room_full, "Room is full") if s["players"].size >= MAX_PLAYERS
          raise Error.new(:name_taken, "That name is taken") if s["players"].values.any? { _1["name"].casecmp?(name) }
          player = self.class.new_player(name)
          s["players"][player["id"]] = player
          created = true
        end
        session_id = s["session_id"]
      end
      Metrics::GameRecorder.joined(session_id, player, visitor) if created
      broadcast!
      player
    end

    def set_connected!(player_id, connected)
      changed = false
      Store.update(code) do |s|
        p = s["players"][player_id]
        if p && !p["bot"] && p["connected"] != connected
          p["connected"] = connected
          changed = true
        end
      end
      broadcast! if changed
    end

    def add_bots!(count, accuracy: 0.3..0.9)
      Store.update(code) do |s|
        raise Error.new(:game_started, "Bots can only join in the lobby") unless s["phase"] == "lobby"
        names = BOT_NAMES - s["players"].values.map { _1["name"] }
        count.to_i.clamp(0, MAX_PLAYERS - s["players"].size).times do |i|
          bot = self.class.new_player(names[i] || "Bot#{rand(100..999)}", bot: true, accuracy: rand(accuracy).round(2))
          s["players"][bot["id"]] = bot
        end
      end
      broadcast!
    end

    def start!(player_id, now: Clock.now_ms)
      started = nil
      Store.update(code) do |s|
        raise Error.new(:not_host, "Only the host can start the game") unless s["host_id"] == player_id
        raise Error.new(:already_started, "Game already started") unless s["phase"] == "lobby"
        s["questions"] = pick_questions(s)
        raise Error.new(:no_questions, "No approved questions match those settings") if s["questions"].empty?
        s["phase"] = "intro"
        s["phase_ends_at"] = now + s["timing"]["intro_ms"]
        started = s.deep_dup
      end
      Metrics::GameRecorder.started(started, now: Time.at(now / 1000.0))
      broadcast!
      Runner.ensure_running(code)
    end

    # Host-only. Sends everyone in a finished game back to the lobby of the same room: same players and
    # tokens, scores wiped, a fresh metrics record, and the questions just played set aside so the next
    # game doesn't repeat them (until the pool runs low).
    def rematch!(player_id)
      fresh = nil
      Store.update(code) do |s|
        raise Error.new(:not_host, "Only the host can start another game") unless s["host_id"] == player_id
        raise Error.new(:wrong_phase, "The game isn't over yet") unless s["phase"] == "final"
        s["used_question_ids"] = (Array(s["used_question_ids"]) + s["questions"].map { _1["id"] }).uniq
        s["players"].each_value do |p|
          p.merge!("score" => 0, "total_ms" => 0, "correct" => 0, "answered" => 0, "streak" => 0, "best_streak" => 0)
        end
        s.merge!("phase" => "lobby", "questions" => [], "index" => -1, "phase_ends_at" => nil, "question_started_at" => nil,
                 "deadline_at" => nil, "answers" => {}, "results" => {}, "rounds_played" => s["rounds_played"].to_i + 1)
        fresh = s.deep_dup
      end
      session_id = Metrics::GameRecorder.created(fresh, fresh["players"][fresh["host_id"]], {})
      if session_id
        Store.update(code) { _1["session_id"] = session_id }
        fresh["players"].each_value { Metrics::GameRecorder.joined(session_id, _1, {}) unless _1["id"] == fresh["host_id"] }
      end
      broadcast!
    end

    # Records a player's answer if the question is open and the deadline hasn't passed.
    def answer!(player_id, choice, now: Clock.now_ms)
      Store.update(code) do |s|
        raise Error.new(:wrong_phase, "No question is open") unless s["phase"] == "question"
        raise Error.new(:unknown_player, "Unknown player") unless s["players"].key?(player_id)
        raise Error.new(:too_late, "Time's up") if now > s["deadline_at"]
        raise Error.new(:already_answered, "Already answered") if s["answers"].key?(player_id)
        q = s["questions"][s["index"]]
        raise Error.new(:invalid_choice, "Not one of the options") unless q["options"].include?(choice)
        s["answers"][player_id] = { "choice" => choice, "ms" => [now - s["question_started_at"], 0].max }
      end
      broadcast!(only: [player_id])
    end

    # Moves the game on when a timer has run out. Called by the Runner every tick.
    def advance!(now: Clock.now_ms)
      changed = false
      stats = []
      finished = nil
      Store.update(code) do |s|
        case s["phase"]
        when "intro"
          changed = begin_question!(s, 0, now) if now >= s["phase_ends_at"]
        when "question"
          if now >= s["deadline_at"] || all_answered?(s)
            stats = close_question!(s, now)
            changed = true
          end
        when "reveal"
          if now >= s["phase_ends_at"]
            if s["index"] + 1 < s["questions"].size
              changed = begin_question!(s, s["index"] + 1, now)
            else
              s["phase"] = "final"
              finished = s.deep_dup
              changed = true
            end
          end
        end
      end
      stats.each { |id, correct, ms| Question.find_by(id: id)&.record_result!(correct: correct, answer_ms: ms) }
      Metrics::GameRecorder.finished(finished, now: Time.at(now / 1000.0)) if finished
      broadcast! if changed
      changed
    end

    def finished? = state["phase"] == "final"

    def broadcast!(only: nil) = Broadcaster.push(state, only: only)

    private

    def pick_questions(s)
      city = City.find_by!(slug: s["city_slug"])
      topics = Topic.where(slug: s["settings"]["topics"])
      scope = Question.approved.for_city(city).with_any_topic(topics.presence).with_difficulty(DIFFICULTY_LEVELS[s["settings"]["difficulty"]])
      count = s["settings"]["count"]
      used = Array(s["used_question_ids"])
      picked = used.empty? ? [] : scope.where.not(id: used).includes(:topics).order(Arel.sql("RANDOM()")).limit(count).to_a
      # Fresh questions first; if the pool is nearly spent, top up with ones already played.
      picked += scope.where.not(id: picked.map(&:id)).includes(:topics).order(Arel.sql("RANDOM()")).limit(count - picked.size).to_a if picked.size < count
      picked.map do |q|
        options = q.options
        { "id" => q.id, "prompt" => q.prompt, "correct" => q.correct_answer, "options" => options,
          "display_options" => options.shuffle, "difficulty" => q.difficulty,
          "explanation" => q.explanation.presence, "source_url" => q.source_url.to_s.match?(%r{\Ahttps?://}i) ? q.source_url : nil,
          "topics" => q.topics.map { { "slug" => _1.slug, "name" => _1.name, "icon" => _1.icon, "group" => _1.category_group } } }
      end
    end

    def begin_question!(s, index, now)
      s["phase"] = "question"
      s["index"] = index
      s["answers"] = {}
      s["results"] = {}
      s["question_started_at"] = now
      s["deadline_at"] = now + s["timing"]["question_ms"]
      true
    end

    def all_answered?(s)
      active = s["players"].values.select { _1["connected"] || _1["bot"] }
      active.any? && active.all? { s["answers"].key?(_1["id"]) }
    end

    # Scores everyone, moves to reveal. Returns [[question_id, correct, ms], ...] for stats.
    def close_question!(s, now)
      q = s["questions"][s["index"]]
      limit = s["timing"]["question_ms"]
      stats = []
      s["players"].each_value do |p|
        a = s["answers"][p["id"]]
        correct = !a.nil? && a["choice"] == q["correct"]
        ms = a ? a["ms"] : limit
        pts = Scoring.score(correct: correct, difficulty: q["difficulty"], elapsed_ms: ms, limit_ms: limit,
                            streak_before: p["streak"].to_i, double: Scoring.double?(s["index"], s["questions"].size))
        p["streak"] = correct ? p["streak"].to_i + 1 : 0
        p["best_streak"] = [ p["best_streak"].to_i, p["streak"] ].max
        p["score"] += pts[:points]
        p["total_ms"] += ms
        p["answered"] = p["answered"].to_i + 1 if a
        p["correct"] = p["correct"].to_i + 1 if correct
        s["results"][p["id"]] = { "choice" => a&.fetch("choice"), "correct" => correct, "ms" => ms,
                                  "base" => pts[:base], "bonus" => pts[:bonus], "streak_bonus" => pts[:streak_bonus],
                                  "multiplier" => pts[:multiplier], "streak" => p["streak"], "points" => pts[:points] }
        stats << [q["id"], correct, ms] unless p["bot"] # bots would skew the per-question stats
      end
      s["phase"] = "reveal"
      s["phase_ends_at"] = now + s["timing"]["reveal_ms"]
      stats
    end
  end
end
