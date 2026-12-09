require "rails_helper"

RSpec.describe "GET /api/v1/cities/:slug" do
  it "returns the theme and topics" do
    create(:city, slug: "buffalo", name: "Buffalo, NY")
    create(:topic, slug: "food", name: "Food")
    get "/api/v1/cities/buffalo"
    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["theme"]).to include("primary", "accent", "deep", "highlight")
    expect(body["topics"].map { _1["slug"] }).to eq ["food"]
  end

  it "404s for unknown or inactive cities" do
    create(:city, slug: "off", active: false)
    get "/api/v1/cities/off"
    expect(response).to have_http_status(:not_found)
    get "/api/v1/cities/nope"
    expect(response).to have_http_status(:not_found)
  end
end
