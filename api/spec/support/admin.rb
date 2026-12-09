module AdminHelpers
  def admin_headers(admin = AdminUser.first || create_admin)
    { "Authorization" => "Bearer #{admin.generate_token_for(:api)}" }
  end

  def create_admin(email: "boss@example.com", password: "correct horse battery")
    AdminUser.create!(email: email, password: password)
  end
end
RSpec.configure do |c|
  c.include AdminHelpers
  c.include ActiveSupport::Testing::TimeHelpers
  c.before { Api::V1::Admin::SessionsController::LIMITER.clear }
end
