class User < ApplicationRecord
  has_many :runs, dependent: :nullify
  has_many :created_challenges, class_name: "Challenge", foreign_key: :creator_id, inverse_of: :creator, dependent: :restrict_with_error

  has_many :friendships, dependent: :delete_all
  has_many :friends, through: :friendships

  # Signed, expiring API token (sent as Authorization: Bearer ...).
  generates_token_for :session, expires_in: 90.days

  normalizes :email, with: ->(e) { e.to_s.strip.downcase }
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :display_name, presence: true, length: { maximum: Game::NameFilter::MAX_LENGTH }

  def self.default_name(email)
    email.to_s.split("@").first.to_s.gsub(/[^\p{L}\p{N} ._-]/, "").first(Game::NameFilter::MAX_LENGTH).presence || "Player"
  end

  def challenges = Challenge.where(creator_id: id).or(Challenge.where(opponent_id: id))
end
