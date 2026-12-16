# One person answering a fixed list of questions, with the server holding the clock. Used for Solo games and for each
# player's turn in a Challenge round. Phases: question -> reveal -> question ... -> finished.
class Run < ApplicationRecord
  QUESTION_MS = 10_000
  GRACE_MS = 2_000 # network allowance on top of the 10 seconds; scoring still caps elapsed time at the limit
  KINDS = %w[solo challenge daily].freeze

  # Timed play: one clock for the whole run; answer as many as you can. A wrong answer costs nothing (you just move
  # on), a right one scores 100, plus a small bonus for harder questions. No speed bonus: the clock is the pressure.
  TIME_CHOICES = [ 60, 90, 120, 180, 300 ].freeze
  TIMED_POOL = 120 # questions dealt up front, far more than anyone can answer
  TIMED_BASE = 100
  TIMED_BONUS = { 1 => 0, 2 => 5, 3 => 10 }.freeze

  belongs_to :user, optional: true
  belongs_to :city
  belongs_to :challenge_round, optional: true

  has_secure_token :token
  validates :kind, inclusion: { in: KINDS }

  scope :finished, -> { where(phase: "finished") }
  scope :solo, -> { where(kind: "solo") }
  scope :daily, -> { where(kind: "daily") }

  # Builds and starts a run on freshly drawn questions. `question_ids` can be passed to fix them (Challenge rounds).
  def self.begin!(city:, kind:, settings:, user: nil, challenge_round: nil, question_ids: nil, visitor: {}, now: Time.current)
    ids = question_ids || Run.draw_questions(city, settings)
    raise Game::Error.new(:no_questions, "No approved questions match those settings") if ids.empty?
    timed = settings.to_h.stringify_keys["format"] == "timed"
    create!(city: city, kind: kind, user: user, challenge_round: challenge_round, question_ids: ids, settings: settings,
            visitor: visitor.to_h, question_started_at: now,
            ends_at: timed ? now + settings.to_h.stringify_keys["time_limit_s"].to_i.seconds : nil)
  end

  # Today's daily for this person: their existing run if a signed-in player already has one, otherwise a new run on
  # the day's shared questions. (Anonymous players are held to one try by their own device.)
  def self.begin_daily!(city:, user: nil, visitor: {}, now: Time.current)
    date = Game::Daily.today(now)
    existing = user && Run.find_by(user: user, city: city, daily_on: date)
    return existing if existing
    ids = Game::Daily.question_ids(city, date)
    raise Game::Error.new(:no_questions, "No questions are available today") if ids.empty?
    create!(city: city, kind: "daily", user: user, daily_on: date, question_ids: ids, visitor: visitor.to_h, question_started_at: now,
            settings: { "count" => ids.size, "difficulty" => "mixed", "daily" => true })
  end

  # Random approved questions for a city, optionally excluding ones already used.
  def self.draw_questions(city, settings, exclude: [])
    s = settings.to_h.stringify_keys
    topics = Topic.where(slug: Array(s["topic_slugs"]))
    levels = Game::Room::DIFFICULTY_LEVELS[s["difficulty"].to_s]
    scope = Question.approved.for_city(city).with_any_topic(topics.presence).with_difficulty(levels)
    scope = scope.where.not(id: exclude) if exclude.any?
    return scope.order(Arel.sql("RANDOM()")).limit(TIMED_POOL).pluck(:id) if s["format"] == "timed"
    Game::Deal.pick(scope, s["count"].to_i.clamp(1, 30), mixed: levels.nil?).map(&:id)
  end

  def finished? = phase == "finished"
  def timed? = settings.to_h["format"] == "timed"
  def ends_at_ms = ends_at && (ends_at.to_f * 1000).to_i
  def time_limit_ms = settings.to_h["time_limit_s"].to_i * 1000
  def total = question_ids.size
  def current_question = questions_by_id[question_ids[position]]
  def questions_by_id = (@questions_by_id ||= Question.where(id: question_ids).includes(:topics).index_by(&:id))
  # This question's time: 10 seconds, plus reading time for long ones (Game::Timing).
  def limit_ms_for(q) = Game::Timing.limit_ms(q.prompt, q.options, QUESTION_MS)
  def current_limit_ms = current_question ? limit_ms_for(current_question) : QUESTION_MS
  def deadline_ms = question_started_at && ((question_started_at.to_f * 1000).to_i + current_limit_ms)

  # Applies a missed deadline: an unanswered question scores nothing and moves to its reveal.
  def sync!(now: Time.current)
    return self unless phase == "question"
    if timed?
      finish_timed!(ends_at) if now > ends_at + (GRACE_MS / 1000.0).seconds
      return self
    end
    return self if elapsed_ms(now) <= current_limit_ms + GRACE_MS
    record_answer!(nil, now)
    self
  end

  def answer!(choice, now: Time.current)
    with_lock do
      sync!(now: now)
      raise Game::Error.new(:wrong_phase, "No question is open") unless phase == "question"
      raise Game::Error.new(:invalid_choice, "Not one of the options") unless current_question.options.include?(choice)
      timed? ? record_timed_answer!(choice, now) : record_answer!(choice, now)
    end
    self
  end

  # From a reveal to the next question, or to the end.
  def advance!(now: Time.current)
    with_lock do
      sync!(now: now)
      raise Game::Error.new(:wrong_phase, "Answer the question first") unless phase == "reveal"
      if position + 1 < total
        update!(position: position + 1, phase: "question", question_started_at: now)
      else
        update!(phase: "finished", finished_at: now)
        after_finish!
      end
    end
    self
  end

  # JSON for the player. The correct answer only appears in reveal/finished views.
  def view(now: Time.current)
    with_lock { sync!(now: now) } if phase == "question" && persisted?
    base = { id: id, token: token, kind: kind, phase: phase, server_now: (now.to_f * 1000).to_i, index: position, total: total,
             score: score, correct_count: correct_count, question_ms: timed? ? time_limit_ms : current_limit_ms, timed: timed? }
    case phase
    when "question" then base.merge(question_view)
    when "reveal" then base.merge(reveal_view)
    else base.merge(summary_view)
    end
  end

  def summary
    { score: score, correct_count: correct_count, total: timed? ? answers.size : total, total_ms: total_ms, timed: timed?,
      time_limit_s: timed? ? settings["time_limit_s"].to_i : nil,
      answers: answers.map { |a| q = questions_by_id[a["qid"]]; a.merge("prompt" => q.prompt, "correct_answer" => q.correct_answer) } }
  end

  private

  def elapsed_ms(now) = ((now - question_started_at) * 1000).to_i

  def record_answer!(choice, now)
    q = current_question
    limit = limit_ms_for(q)
    ms = [elapsed_ms(now), limit].min
    correct = !choice.nil? && choice == q.correct_answer
    streak_before = answers.reverse.take_while { _1["correct"] }.size
    pts = Game::Scoring.score(correct: correct, difficulty: q.difficulty, elapsed_ms: ms, limit_ms: limit,
                              streak_before: streak_before, double: Game::Scoring.double?(position, total))
    answer = { "qid" => q.id, "choice" => choice, "correct" => correct, "ms" => ms, "points" => pts[:points], "base" => pts[:base],
               "bonus" => pts[:bonus], "streak_bonus" => pts[:streak_bonus], "multiplier" => pts[:multiplier], "streak" => correct ? streak_before + 1 : 0 }
    update!(answers: answers + [answer], phase: "reveal", score: score + pts[:points],
            correct_count: correct_count + (correct ? 1 : 0), total_ms: total_ms + ms)
    q.record_result!(correct: correct, answer_ms: ms)
  end

  def question_view
    q = current_question
    view = { prompt: q.prompt, options: shuffled(q), topics: topics_of(q), difficulty: q.difficulty, deadline_at: timed? ? ends_at_ms : deadline_ms,
             double: !timed? && Game::Scoring.double?(position, total) }
    # Timed play has no reveal screen, so the previous answer comes back with the next question.
    view[:previous] = previous_view if timed? && answers.any?
    view
  end

  def previous_view
    a = answers.last
    q = questions_by_id[a["qid"]]
    { correct: a["correct"], choice: a["choice"], correct_answer: q.correct_answer, points: a["points"] }
  end

  def reveal_view
    q = current_question
    a = answers.last
    { prompt: q.prompt, options: shuffled(q), topics: topics_of(q), correct: q.correct_answer, explanation: q.explanation.presence,
      source_url: q.source_url.to_s.match?(%r{\Ahttps?://}i) ? q.source_url : nil, last: position + 1 >= total,
      result: a.slice("choice", "correct", "ms", "points", "base", "bonus", "streak_bonus", "multiplier", "streak") }
  end

  def summary_view = { summary: summary }.merge(daily_on ? { daily: daily_view } : {})

  # Where today's result stands: how many played, who's on top, and (once enough people have played) the percentile.
  def daily_view
    cohort = Run.finished.where(city_id: city_id, kind: "daily", daily_on: daily_on)
    players = cohort.count
    others = players - 1
    lower = cohort.where("score < ?", score).count
    top = cohort.includes(:user).order(score: :desc, total_ms: :asc).limit(5).map { { name: _1.user&.display_name, score: _1.score } }
    { number: Game::Daily.number(daily_on), date: daily_on.iso8601, players: players, top: top,
      beat_pct: others >= Game::Daily::MIN_OTHERS ? (lower * 100.0 / others).floor : nil,
      streak: user ? Game::Daily.streak(user, city, daily_on) : nil, next_at: Game::Daily.next_at_ms(daily_on) }
  end

  def record_timed_answer!(choice, now)
    q = current_question
    ms = [ elapsed_ms(now), time_limit_ms ].min
    correct = choice == q.correct_answer
    bonus = correct ? TIMED_BONUS.fetch(q.difficulty, 0) : 0
    points = correct ? TIMED_BASE + bonus : 0
    answer = { "qid" => q.id, "choice" => choice, "correct" => correct, "ms" => ms, "points" => points, "base" => correct ? TIMED_BASE : 0, "bonus" => bonus }
    attrs = { answers: answers + [ answer ], score: score + points, correct_count: correct_count + (correct ? 1 : 0), total_ms: total_ms + ms }
    q.record_result!(correct: correct, answer_ms: ms)
    if now >= ends_at || position + 1 >= total
      update!(attrs)
      finish_timed!([ now, ends_at ].min)
    else
      update!(attrs.merge(position: position + 1, question_started_at: now))
    end
  end

  def finish_timed!(at)
    update!(phase: "finished", finished_at: at)
    after_finish!
  end

  def shuffled(q) = Game::Shuffler.for_player({ "options" => q.options, "id" => q.id }, token, position)
  def topics_of(q) = q.topics.map { { slug: _1.slug, name: _1.name, icon: _1.icon, group: _1.category_group } }

  def after_finish!
    Metrics::RunRecorder.finished(self)
    challenge_round&.run_finished!(self)
  end
end
