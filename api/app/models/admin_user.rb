class AdminUser < ApplicationRecord
  has_secure_password
  # Signed, expiring API token. Changing the password invalidates old tokens.
  generates_token_for(:api, expires_in: 12.hours) { password_salt&.last(10) }

  normalizes :email, with: ->(e) { e.strip.downcase }
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 10 }, allow_nil: true
end
