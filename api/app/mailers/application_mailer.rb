class ApplicationMailer < ActionMailer::Base
  FROM = ENV.fetch("MAIL_FROM", "Local Legends <no-reply@locallegends.fun>")
  default from: FROM
  layout "mailer"

  private

  def app_url = ENV.fetch("APP_URL", "https://locallegends.fun").chomp("/")
end
