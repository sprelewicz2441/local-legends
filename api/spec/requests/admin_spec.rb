require "rails_helper"

RSpec.describe "Admin API" do
  let!(:admin) { create_admin }
  let(:city) { create(:city, slug: "buffalo") }
  let!(:history) { create(:topic, slug: "history", category_group: "history") }
  let!(:food) { create(:topic, slug: "food", category_group: "food") }
  let(:h) { admin_headers(admin) }

  describe "auth" do
    it "rejects every endpoint without a valid token" do
      get "/api/v1/admin/questions"
      expect(response).to have_http_status(:unauthorized)
      get "/api/v1/admin/meta", headers: { "Authorization" => "Bearer nope" }
      expect(response).to have_http_status(:unauthorized)
      post "/api/v1/admin/batches", params: {}
      expect(response).to have_http_status(:unauthorized)
    end

    it "logs in with email + password and returns a working token" do
      post "/api/v1/admin/session", params: { email: "BOSS@example.com", password: "correct horse battery" }, as: :json
      expect(response).to have_http_status(:ok)
      get "/api/v1/admin/session", headers: { "Authorization" => "Bearer #{response.parsed_body['token']}" }
      expect(response.parsed_body).to eq("email" => "boss@example.com")
    end

    it "gives the same error for a wrong password and an unknown email" do
      post "/api/v1/admin/session", params: { email: "boss@example.com", password: "nope" }, as: :json
      a = response.parsed_body
      post "/api/v1/admin/session", params: { email: "ghost@example.com", password: "nope" }, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to eq a
    end

    it "rate limits repeated login attempts" do
      9.times { post "/api/v1/admin/session", params: { email: "boss@example.com", password: "bad" }, as: :json }
      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "reviewing questions" do
    let!(:draft) { create(:question, city: city, status: "draft", generated_by: "ai", source_url: "https://a.test/x", source_verified: true).tap { _1.topics << history } }

    it "lists with filters, search, and status counts" do
      create(:question, city: city, status: "approved", prompt: "Wings?").topics << food
      get "/api/v1/admin/questions", params: { status: "draft" }, headers: h
      expect(response.parsed_body["questions"].map { _1["id"] }).to eq [draft.id]
      expect(response.parsed_body["counts"]).to eq("draft" => 1, "approved" => 1)
      get "/api/v1/admin/questions", params: { topic: "food" }, headers: h
      expect(response.parsed_body["questions"].map { _1["prompt"] }).to eq ["Wings?"]
      get "/api/v1/admin/questions", params: { q: "wing" }, headers: h
      expect(response.parsed_body["total"]).to eq 1
    end

    it "approves and rejects with a review timestamp, and can send back to draft" do
      post "/api/v1/admin/questions/#{draft.id}/approve", headers: h
      expect(response.parsed_body).to include("status" => "approved")
      expect(draft.reload.reviewed_at).to be_present
      expect(Question.approved).to contain_exactly(draft)
      post "/api/v1/admin/questions/#{draft.id}/reject", headers: h
      expect(draft.reload.status).to eq "rejected"
      expect(Question.approved).to be_empty
      post "/api/v1/admin/questions/#{draft.id}/reset", headers: h
      expect(draft.reload).to have_attributes(status: "draft", reviewed_at: nil)
    end

    it "edits text, answers, difficulty and topics" do
      patch "/api/v1/admin/questions/#{draft.id}", params: { prompt: "Edited?", correct_answer: "New", wrong_answers: %w[x y z], difficulty: 3, topic_slugs: %w[food history] }, headers: h, as: :json
      expect(response).to have_http_status(:ok)
      expect(draft.reload).to have_attributes(prompt: "Edited?", correct_answer: "New", wrong_answers: %w[x y z], difficulty: 3)
      expect(draft.topics.map(&:slug)).to match_array %w[food history]
    end

    it "rejects invalid edits with a readable message and leaves the question unchanged" do
      patch "/api/v1/admin/questions/#{draft.id}", params: { wrong_answers: %w[only two] }, headers: h, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["message"]).to include("Wrong answers")
      expect(draft.reload.wrong_answers).to eq %w[Wrong1 Wrong2 Wrong3]
    end

    it "clears the 'verified' flag when the source link is changed by hand" do
      patch "/api/v1/admin/questions/#{draft.id}", params: { source_url: "https://b.test/y" }, headers: h, as: :json
      expect(draft.reload).to have_attributes(source_url: "https://b.test/y", source_verified: false)
    end

    it "includes stats and flags, and filters/sorts by them" do
      bad = create(:question, city: city, prompt: "Hard one?", times_served: 40, times_correct: 4)
      create(:question, city: city, prompt: "Fine?", times_served: 40, times_correct: 24)
      get "/api/v1/admin/questions", params: { flagged: "1" }, headers: h
      expect(response.parsed_body["questions"].map { _1["id"] }).to eq [bad.id]
      expect(response.parsed_body["questions"].first).to include("percent_correct" => 10.0, "flags" => ["too_hard"])
      get "/api/v1/admin/questions", params: { sort: "pct_asc" }, headers: h
      expect(response.parsed_body["questions"].first["id"]).to eq bad.id
    end
  end

  describe "generation batches" do
    before { city }

    it "refuses to generate without an API key" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("ANTHROPIC_API_KEY").and_return(nil)
      allow(ENV).to receive(:[]).with("ANTHROPIC_AUTH_TOKEN").and_return(nil)
      post "/api/v1/admin/batches", params: { city_slug: "buffalo", topic_slugs: ["history"], count: 5 }, headers: h, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq "missing_api_key"
    end

    it "starts a batch for a city, topics and count" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("ANTHROPIC_API_KEY").and_return("test-key")
      batch = create(:generation_batch, city: city)
      expect(Questions::BatchRunner).to receive(:start!).with(city: city, topic_slugs: ["history"], count: 12, difficulty: "2").and_return(batch)
      post "/api/v1/admin/batches", params: { city_slug: "buffalo", topic_slugs: ["history"], count: 12, difficulty: "2" }, headers: h, as: :json
      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("id" => batch.id, "status" => "running")
    end

    it "marks batches stuck 'running' for too long as failed" do
      old = create(:generation_batch, city: city, created_at: 20.minutes.ago)
      get "/api/v1/admin/batches", headers: h
      expect(old.reload.status).to eq "failed"
    end
  end
end

RSpec.describe "Admin metrics API" do
  let!(:admin) { create_admin }
  let(:h) { admin_headers(admin) }
  let!(:city) { create(:city, slug: "buffalo") }

  def game(created_at:, status: "finished", **attrs)
    g = GameSession.create!({ city: city, code: "AB#{rand(10..99)}", status: status, created_at: created_at, started_at: created_at + 1.minute,
                              finished_at: created_at + 6.minutes, human_count: 2, top_score: 400, avg_score: 300, accuracy: 0.6,
                              winner_name: "Maria", winner_score: 400, from_buffalo: true }.merge(attrs))
    g.game_players.create!(player_id: "a#{g.id}", name: "Maria", host: true, score: 400, geo_country: "US", geo_city: "Buffalo", from_buffalo: true, device: "mobile", source: "promo")
    g.game_players.create!(player_id: "b#{g.id}", name: "Dev", score: 200, geo_country: "CA", device: "desktop")
    g.game_players.create!(player_id: "c#{g.id}", name: "Bot", bot: true)
    g
  end

  it "requires an admin" do
    get "/api/v1/admin/metrics"
    expect(response).to have_http_status(:unauthorized)
  end

  it "summarises games, players, location, source, origin and the winner list" do
    game(created_at: 2.days.ago)
    game(created_at: 1.day.ago, status: "lobby", started_at: nil, finished_at: nil, winner_name: nil, winner_score: nil, top_score: nil, avg_score: nil, accuracy: nil)
    game(created_at: 60.days.ago)

    get "/api/v1/admin/metrics", params: { days: 30 }, headers: h
    expect(response).to have_http_status(:ok)
    b = response.parsed_body
    expect(b["totals"]).to include("games_created" => 2, "games_started" => 1, "games_finished" => 1, "completion_rate" => 1.0,
                                   "start_rate" => 0.5, "players" => 4, "from_buffalo_players" => 2, "avg_top_score" => 400, "avg_duration_s" => 300)
    expect(b["totals"]["from_buffalo_pct"]).to eq 0.5
    expect(b["countries"]["top"]).to eq [{ "label" => "CA", "count" => 2 }, { "label" => "US", "count" => 2 }]
    expect(b["cities"]).to include("unknown" => 2)
    expect(b["sources"]["top"]).to eq [{ "label" => "promo", "count" => 2 }]
    expect(b["devices"]["top"].map { _1["label"] }).to match_array %w[mobile desktop]
    expect(b["origin"]).to eq("from_buffalo" => 2, "elsewhere" => 2)
    expect(b["modes"]["top"]).to eq [{ "label" => "party", "count" => 2 }]
    expect(b["daily"].size).to eq 30
    expect(b["daily"].sum { _1["games"] }).to eq 2
    expect(b["hours"].sum).to eq 2
    expect(b["weekdays"].size).to eq 7
    expect(b["recent_games"].map { _1["status"] }).to eq %w[lobby finished]
    expect(b["recent_games"].last).to include("winner" => "Maria", "winner_score" => 400, "duration_s" => 300, "from_buffalo" => true)
  end

  it "covers all time, and handles an empty database" do
    get "/api/v1/admin/metrics", params: { days: "all" }, headers: h
    expect(response.parsed_body).to include("daily" => [], "recent_games" => [])
    expect(response.parsed_body["totals"]).to include("games_created" => 0, "completion_rate" => nil, "from_buffalo_pct" => nil)
    game(created_at: 90.days.ago)
    get "/api/v1/admin/metrics", params: { days: "all" }, headers: h
    expect(response.parsed_body["totals"]["games_created"]).to eq 1
    expect(response.parsed_body["daily"].first["date"]).to eq 90.days.ago.in_time_zone("America/New_York").to_date.iso8601
  end

  it "breaks games down by format, time limit and difficulty, and filters by mode" do
    game(created_at: 1.day.ago)                                                               # party: rounds, mixed
    game(created_at: 1.day.ago, mode: "solo", settings: { "format" => "timed", "time_limit_s" => 90, "difficulty" => "hard" })
    game(created_at: 1.day.ago, mode: "solo", settings: { "format" => "timed", "time_limit_s" => 60, "difficulty" => "hard" })
    game(created_at: 1.day.ago, mode: "challenge", settings: { "format" => "rounds", "difficulty" => "easy" })

    get "/api/v1/admin/metrics", params: { days: 30 }, headers: h
    b = response.parsed_body
    expect(b["formats"]["top"]).to eq [{ "label" => "rounds", "count" => 2 }, { "label" => "timed", "count" => 2 }]
    expect(b["time_limits"]["top"]).to eq [{ "label" => "60 s", "count" => 1 }, { "label" => "90 s", "count" => 1 }]
    expect(b["difficulties"]["top"].to_h { [_1["label"], _1["count"]] }).to eq("hard" => 2, "easy" => 1, "mixed" => 1)
    expect(b["recent_games"].find { _1["mode"] == "solo" }).to include("format" => "timed", "difficulty" => "hard")
    expect(b["recent_games"].find { _1["mode"] == "party" }).to include("format" => "rounds", "difficulty" => "mixed", "time_limit_s" => nil)

    get "/api/v1/admin/metrics", params: { days: 30, mode: "solo" }, headers: h
    b = response.parsed_body
    expect(b["range"]["mode"]).to eq "solo"
    expect(b["totals"]["games_created"]).to eq 2
    expect(b["formats"]["top"]).to eq [{ "label" => "timed", "count" => 2 }]
    expect(b["modes"]["top"].sum { _1["count"] }).to eq 4 # the mode chart still shows everything

    get "/api/v1/admin/metrics", params: { days: 30, mode: "party" }, headers: h
    expect(response.parsed_body["totals"]["games_created"]).to eq 1
    get "/api/v1/admin/metrics", params: { days: 30, mode: "bogus" }, headers: h
    expect(response.parsed_body["totals"]["games_created"]).to eq 4
  end
end
