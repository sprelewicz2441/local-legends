class City < ApplicationRecord
  THEME_KEYS = %w[primary accent deep highlight].freeze
  HEX = /\A#\h{6}\z/

  has_many :questions, dependent: :restrict_with_error

  validates :name, :slug, presence: true
  validates :slug, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }
  validate :theme_has_valid_colors

  scope :active, -> { where(active: true) }

  private

  def theme_has_valid_colors
    THEME_KEYS.each do |k|
      errors.add(:theme, "#{k} must be a #RRGGBB color") unless theme[k].to_s.match?(HEX)
    end
  end
end
