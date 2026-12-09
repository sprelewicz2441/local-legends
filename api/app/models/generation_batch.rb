class GenerationBatch < ApplicationRecord
  STATUSES = %w[running done failed].freeze

  belongs_to :city
  has_many :questions, foreign_key: :batch_id, inverse_of: :batch, dependent: :nullify

  validates :status, inclusion: { in: STATUSES }
  validates :requested_count, numericality: { in: 1..40 }
end
