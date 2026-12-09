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
