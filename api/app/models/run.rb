# One person answering a fixed list of questions, with the server holding the clock. Used for Solo games and for each
# player's turn in a Challenge round. Phases: question -> reveal -> question ... -> finished.
class Run < ApplicationRecord
  QUESTION_MS = 10_000
  GRACE_MS = 2_000 # network allowance on top of the 10 seconds; scoring still caps elapsed time at the limit
  KINDS = %w[solo challenge].freeze

  belongs_to :user, optional: true
  belongs_to :city
  belongs_to :challenge_round, optional: true

  has_secure_token :token
  validates :kind, inclusion: { in: KINDS }

  scope :finished, -> { where(phase: "finished") }
  scope :solo, -> { where(kind: "solo") }

  # Builds and starts a run on freshly drawn questions. `question_ids` can be passed to fix them (Challenge rounds).
  def self.begin!(city:, kind:, settings:, user: nil, challenge_round: nil, question_ids: nil, visitor: {}, now: Time.current)
    ids = question_ids || Run.draw_questions(city, settings)
    raise Game::Error.new(:no_questions, "No approved questions match those settings") if ids.empty?
    run = create!(city: city, kind: kind, user: user, challenge_round: challenge_round, question_ids: ids, settings: settings,
                  visitor: visitor.to_h, question_started_at: now)
    run
  end

  # Random approved questions for a city, optionally excluding ones already used.
  def self.draw_questions(city, settings, exclude: [])
    s = settings.to_h.stringify_keys
    topics = Topic.where(slug: Array(s["topic_slugs"]))
    levels = Game::Room::DIFFICULTY_LEVELS[s["difficulty"].to_s]
    scope = Question.approved.for_city(city).with_any_topic(topics.presence).with_difficulty(levels)
    scope = scope.where.not(id: exclude) if exclude.any?
    scope.order(Arel.sql("RANDOM()")).limit(s["count"].to_i.clamp(1, 30)).pluck(:id)
  end

  def finished? = phase == "finished"
  def total = question_ids.size
  def current_question = questions_by_id[question_ids[position]]
  def questions_by_id = (@questions_by_id ||= Question.where(id: question_ids).includes(:topics).index_by(&:id))
  def deadline_ms = question_started_at && ((question_started_at.to_f * 1000).to_i + QUESTION_MS)

  # Applies a missed deadline: an unanswered question scores nothing and moves to its reveal.
  def sync!(now: Time.current)
    return self unless phase == "question"
    return self if elapsed_ms(now) <= QUESTION_MS + GRACE_MS
    record_answer!(nil, now)
    self
  end

  def answer!(choice, now: Time.current)
    with_lock do
      sync!(now: now)
      raise Game::Error.new(:wrong_phase, "No question is open") unless phase == "question"
      raise Game::Error.new(:invalid_choice, "Not one of the options") unless current_question.options.include?(choice)
      record_answer!(choice, now)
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
             score: score, correct_count: correct_count, question_ms: QUESTION_MS }
    case phase
    when "question" then base.merge(question_view)
    when "reveal" then base.merge(reveal_view)
    else base.merge(summary_view)
    end
  end

  def summary
    { score: score, correct_count: correct_count, total: total, total_ms: total_ms,
      answers: answers.map { |a| q = questions_by_id[a["qid"]]; a.merge("prompt" => q.prompt, "correct_answer" => q.correct_answer) } }
  end

  private

  def elapsed_ms(now) = ((now - question_started_at) * 1000).to_i

  def record_answer!(choice, now)
    q = current_question
    ms = [elapsed_ms(now), QUESTION_MS].min
    correct = !choice.nil? && choice == q.correct_answer
    pts = Game::Scoring.score(correct: correct, difficulty: q.difficulty, elapsed_ms: ms, limit_ms: QUESTION_MS)
    answer = { "qid" => q.id, "choice" => choice, "correct" => correct, "ms" => ms, "points" => pts[:points], "base" => pts[:base], "bonus" => pts[:bonus] }
    update!(answers: answers + [answer], phase: "reveal", score: score + pts[:points],
            correct_count: correct_count + (correct ? 1 : 0), total_ms: total_ms + ms)
    q.record_result!(correct: correct, answer_ms: ms)
  end

  def question_view
    q = current_question
    { prompt: q.prompt, options: shuffled(q), topics: topics_of(q), difficulty: q.difficulty, deadline_at: deadline_ms }
  end

  def reveal_view
    q = current_question
    a = answers.last
    { prompt: q.prompt, options: shuffled(q), topics: topics_of(q), correct: q.correct_answer, explanation: q.explanation.presence,
      source_url: q.source_url.to_s.match?(%r{\Ahttps?://}i) ? q.source_url : nil, last: position + 1 >= total,
      result: a.slice("choice", "correct", "ms", "points", "base", "bonus") }
  end

  def summary_view = { summary: summary }

  def shuffled(q) = Game::Shuffler.for_player({ "options" => q.options, "id" => q.id }, token, position)
  def topics_of(q) = q.topics.map { { slug: _1.slug, name: _1.name, icon: _1.icon, group: _1.category_group } }

  def after_finish!
    Metrics::RunRecorder.finished(self)
    challenge_round&.run_finished!(self)
  end
end
