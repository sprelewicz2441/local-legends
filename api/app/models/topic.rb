class Topic < ApplicationRecord
  GROUPS = %w[sports history food landmarks culture].freeze

  has_many :question_topics, dependent: :destroy
  has_many :questions, through: :question_topics

  validates :slug, :name, presence: true
  validates :slug, uniqueness: true
  validates :category_group, inclusion: { in: GROUPS }
end
