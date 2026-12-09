require "rails_helper"

RSpec.describe "Rooms API" do
  before { seed_game_questions }

  def create_room(name: "Maria", **settings)
    post "/api/v1/cities/buffalo/rooms", params: { name: name, settings: settings }, as: :json
    response.parsed_body
  end

  it "creates a room and returns a code, player id and token" do
    body = create_room
    expect(response).to have_http_status(:created)
    expect(body).to include("code", "player_id", "token", "is_host" => true)
  end

  it "404s for an unknown city or room, and scopes rooms to their city" do
    post "/api/v1/cities/nowhere/rooms", params: { name: "A" }, as: :json
    expect(response).to have_http_status(:not_found)
    code = create_room["code"]
    create(:city, slug: "rochester")
    get "/api/v1/cities/rochester/rooms/#{code}"
    expect(response).to have_http_status(:not_found)
  end

  it "joins by name and rejects profanity with a readable message" do
    code = create_room["code"]
    post "/api/v1/cities/buffalo/rooms/#{code}/players", params: { name: "Dev" }, as: :json
    expect(response).to have_http_status(:ok)
    post "/api/v1/cities/buffalo/rooms/#{code}/players", params: { name: "shit" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body).to include("error" => "name_not_allowed")
  end

  it "rejoining by name returns the same player and token" do
    code = create_room(name: "Maria")["code"]
    post "/api/v1/cities/buffalo/rooms/#{code}/players", params: { name: "Dev" }, as: :json
    first = response.parsed_body
    post "/api/v1/cities/buffalo/rooms/#{code}/players", params: { name: "dev" }, as: :json
    expect(response.parsed_body.slice("player_id", "token")).to eq first.slice("player_id", "token")
  end

  it "returns a player's own view with a valid token only" do
    room = create_room
    get "/api/v1/cities/buffalo/rooms/#{room['code']}/me", params: { token: room["token"] }
    expect(response.parsed_body).to include("role" => "player", "is_host" => true)
    get "/api/v1/cities/buffalo/rooms/#{room['code']}/me", params: { token: "bad" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "adds bots in dev/test" do
    code = create_room["code"]
    post "/api/v1/cities/buffalo/rooms/#{code}/bots", params: { count: 4 }, as: :json
    expect(response.parsed_body["players"].size).to eq 5
  end
end
