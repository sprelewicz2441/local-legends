class Question < ApplicationRecord
  STATUSES = %w[draft approved rejected].freeze
  DIFFICULTIES = { 1 => "easy", 2 => "medium", 3 => "hard" }.freeze

  belongs_to :city
  belongs_to :batch, class_name: "GenerationBatch", optional: true
  has_many :question_topics, dependent: :destroy
  has_many :topics, through: :question_topics

  validates :prompt, :correct_answer, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :difficulty, inclusion: { in: DIFFICULTIES.keys }
  validate :three_distinct_wrong_answers

  scope :approved, -> { where(status: "approved") }
  scope :for_city, ->(city) { where(city: city) }
  scope :with_any_topic, ->(topics) { topics.blank? ? all : where(id: QuestionTopic.where(topic: topics).select(:question_id)) }
  scope :with_difficulty, ->(levels) { levels.blank? ? all : where(difficulty: levels) }

  FLAG_MIN_SERVED = 20

  # Spots questions worth a second look once enough players have seen them.
  def flags
    return [] if times_served < FLAG_MIN_SERVED
    pct = percent_correct
    f = []
    f << "too_hard" if pct < 25
    f << "too_easy" if pct > 95
    f << "easier_than_labelled" if difficulty == 3 && pct > 85
    f << "harder_than_labelled" if difficulty == 1 && pct < 50
    f
  end

  def avg_answer_ms
    times_served.zero? ? nil : (total_answer_ms.to_f / times_served).round
  end

  def percent_correct
    return nil if times_served.zero?
    (100.0 * times_correct / times_served).round(1)
  end

  def options
    [correct_answer, *wrong_answers]
  end

  # Called once a question has closed for a player.
  def record_result!(correct:, answer_ms:)
    self.class.where(id: id).update_all([
      "times_served = times_served + 1, times_correct = times_correct + ?, total_answer_ms = total_answer_ms + ?",
      correct ? 1 : 0, answer_ms.to_i
    ])
  end

  private

  def three_distinct_wrong_answers
    wrong = Array(wrong_answers)
    errors.add(:wrong_answers, "must contain exactly 3 answers") unless wrong.size == 3
    errors.add(:wrong_answers, "must all differ from the correct answer and each other") unless options.map { _1.to_s.strip.downcase }.uniq.size == options.size
  end
end
