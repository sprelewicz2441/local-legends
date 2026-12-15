# Permanent record of one game (see Metrics::GameRecorder). The live game itself lives in Redis.
class GameSession < ApplicationRecord
  belongs_to :city
  has_many :game_players, dependent: :delete_all

  STATUSES = %w[lobby in_progress finished].freeze
  validates :code, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :since, ->(time) { time ? where(created_at: time..) : all }
  scope :finished, -> { where(status: "finished") }
  scope :started, -> { where.not(started_at: nil) }

  def duration_seconds = started_at && finished_at ? (finished_at - started_at).round : nil
end
