require "rails_helper"

RSpec.describe "Player sign-in" do
  include ActiveJob::TestHelper

  before { Api::V1::AuthController::LIMITER.clear }

  def request_code(email = "ann@example.com") = post("/api/v1/auth/code", params: { email: email, city_slug: "buffalo" }, as: :json)

  def last_code
    mail = ActionMailer::Base.deliveries.last
    mail.text_part.body.decoded[/\b(\d{6})\b/, 1]
  end

  it "emails a code and signs a new person in, creating their account" do
    perform_enqueued_jobs { request_code }
    expect(response).to have_http_status(:no_content)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq ["ann@example.com"]
    expect(mail.subject).to include(last_code)
    expect(mail.text_part.body.decoded).to include("/buffalo/signin?email=ann%40example.com&code=#{last_code}")

    post "/api/v1/auth/verify", params: { email: "Ann@Example.com", code: last_code, name: "Annie" }, as: :json
    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["user"]).to include("email" => "ann@example.com", "name" => "Annie")
    get "/api/v1/me", headers: { "Authorization" => "Bearer #{body['token']}" }
    expect(response.parsed_body).to include("name" => "Annie")
  end

  it "uses the email's first part as the name when none is given, and a safe one if the name is blocked" do
    perform_enqueued_jobs { request_code("maria.k@example.com") }
    post "/api/v1/auth/verify", params: { email: "maria.k@example.com", code: last_code }, as: :json
    expect(response.parsed_body["user"]["name"]).to eq "maria.k"
    perform_enqueued_jobs { request_code("bad@example.com") }
    post "/api/v1/auth/verify", params: { email: "bad@example.com", code: last_code, name: "shit" }, as: :json
    expect(response.parsed_body["user"]["name"]).to eq "Player"
  end

  it "works once only, and a returning person keeps their account" do
    perform_enqueued_jobs { request_code }
    code = last_code
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: code, name: "Annie" }, as: :json
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: code }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(User.count).to eq 1
    perform_enqueued_jobs { request_code }
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: last_code, name: "Other" }, as: :json
    expect(response.parsed_body["user"]["name"]).to eq "Annie"
    expect(User.count).to eq 1
  end

  it "rejects wrong codes, locks a code after 5 tries, and expires after 10 minutes" do
    perform_enqueued_jobs { request_code }
    code = last_code
    5.times { post "/api/v1/auth/verify", params: { email: "ann@example.com", code: "000000" }, as: :json }
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: code }, as: :json
    expect(response).to have_http_status(:unprocessable_content)

    perform_enqueued_jobs { request_code }
    code = last_code
    travel 11.minutes
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: code }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "a new code replaces the old one" do
    perform_enqueued_jobs { request_code }
    old = last_code
    perform_enqueued_jobs { request_code }
    new_code = last_code
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: old }, as: :json unless old == new_code
    expect(response).to have_http_status(:unprocessable_content) unless old == new_code
    post "/api/v1/auth/verify", params: { email: "ann@example.com", code: new_code }, as: :json
    expect(response).to have_http_status(:ok)
  end

  it "validates the email, limits requests, and says so when email isn't configured" do
    request_code("not-an-email")
    expect(response).to have_http_status(:unprocessable_content)
    5.times { request_code }
    request_code
    expect(response).to have_http_status(:too_many_requests)
    Api::V1::AuthController::LIMITER.clear
    allow(Rails.configuration.x).to receive(:email_enabled).and_return(false)
    request_code
    expect(response).to have_http_status(:service_unavailable)
  end

  it "needs a valid token for /me, and lets people change their display name (filtered)" do
    get "/api/v1/me"
    expect(response).to have_http_status(:unauthorized)
    u = make_user
    patch "/api/v1/me", params: { name: "Annie B" }, headers: auth(u), as: :json
    expect(response.parsed_body["name"]).to eq "Annie B"
    patch "/api/v1/me", params: { name: "shit" }, headers: auth(u), as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end
end
