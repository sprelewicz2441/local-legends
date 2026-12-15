class UserMailer < ApplicationMailer
  def login_code(email, code, city_slug)
    @code = code
    @link = "#{app_url}/#{city_slug}/signin?email=#{CGI.escape(email)}&code=#{code}"
    mail(to: email, subject: "#{code} is your Local Legends sign-in code")
  end
end
