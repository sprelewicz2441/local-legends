# A 6-digit one-time sign-in code, valid 10 minutes, 5 tries. Only an HMAC of it is stored.
class LoginCode < ApplicationRecord
  TTL = 10.minutes
  MAX_ATTEMPTS = 5

  # Replaces any earlier code for this email and returns the new plain code.
  def self.issue!(email)
    email = normalize(email)
    where(email: email).delete_all
    code = SecureRandom.random_number(10**6).to_s.rjust(6, "0")
    create!(email: email, code_digest: digest(email, code), expires_at: TTL.from_now)
    code
  end

  # True once, for the right code, in time, within the attempt limit.
  def self.redeem(email, code)
    email = normalize(email)
    record = where(email: email, used_at: nil).order(:id).last
    return false if record.nil? || record.expires_at < Time.current || record.attempts >= MAX_ATTEMPTS
    record.increment!(:attempts)
    ok = ActiveSupport::SecurityUtils.secure_compare(record.code_digest, digest(email, code.to_s.gsub(/\D/, "")))
    record.update!(used_at: Time.current) if ok
    ok
  end

  def self.normalize(email) = email.to_s.strip.downcase
  def self.digest(email, code) = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "login:#{email}:#{code}")
end
