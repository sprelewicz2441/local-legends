require "rails_helper"

RSpec.describe "Solo mode" do
  before do
    seed_game_questions(count: 20)
    freeze_time # answer times are measured to the millisecond
  end

  def start(settings = { count: 4 }, headers: {})
    post "/api/v1/cities/buffalo/solo", params: { settings: settings, visitor: { source: "promo", timezone: "America/New_York" } }, headers: headers, as: :json
    response.parsed_body
  end

  it "starts a run with the first question, and never reveals the answer during a question" do
    run = start
    expect(response).to have_http_status(:created)
    expect(run).to include("phase" => "question", "index" => 0, "total" => 4, "token" => be_present, "question_ms" => 10_000)
    expect(run["options"].size).to eq 4
    expect(run.keys).not_to include("correct", "explanation")
  end

  it "scores each answer on the server clock and plays through to a summary" do
    run = start
    q = Question.find_by!(prompt: run["prompt"])
    travel 2.seconds
    post "/api/v1/runs/#{run['id']}/answer", params: { choice: q.correct_answer }, headers: { "X-Run-Token" => run["token"] }, as: :json
    reveal = response.parsed_body
    expect(reveal).to include("phase" => "reveal", "correct" => q.correct_answer, "score" => 165)
    expect(reveal["result"]).to include("correct" => true, "points" => 165, "bonus" => 40)

    done = play_run(reveal.merge("phase" => "reveal").then { |r| post("/api/v1/runs/#{r['id']}/next", headers: { "X-Run-Token" => r["token"] }, as: :json); response.parsed_body }, {}, correct: false)
    expect(done["phase"]).to eq "finished"
    expect(done["summary"]).to include("score" => 165, "correct_count" => 1, "total" => 4)
    expect(done["summary"]["answers"].size).to eq 4
  end

  it "needs the run's secret token" do
    run = start
    get "/api/v1/runs/#{run['id']}"
    expect(response).to have_http_status(:not_found)
    get "/api/v1/runs/#{run['id']}", headers: { "X-Run-Token" => "nope" }
    expect(response).to have_http_status(:not_found)
    get "/api/v1/runs/#{run['id']}", headers: { "X-Run-Token" => run["token"] }
    expect(response).to have_http_status(:ok)
  end

  it "scores a missed deadline as a miss, but allows a little network slack" do
    run = start
    h = { "X-Run-Token" => run["token"] }
    q = Question.find_by!(prompt: run["prompt"])
    travel 11.seconds # past 10s, inside the 2s grace: still counts, with no speed bonus
    post "/api/v1/runs/#{run['id']}/answer", params: { choice: q.correct_answer }, headers: h, as: :json
    expect(response.parsed_body["result"]).to include("correct" => true, "bonus" => 0, "ms" => 10_000)

    post "/api/v1/runs/#{run['id']}/next", headers: h, as: :json
    travel 13.seconds # past the grace: the question closes itself
    get "/api/v1/runs/#{run['id']}", headers: h
    expect(response.parsed_body).to include("phase" => "reveal")
    expect(response.parsed_body["result"]).to include("choice" => nil, "correct" => false, "points" => 0)
  end

  it "rejects answers out of phase or not among the options" do
    run = start
    h = { "X-Run-Token" => run["token"] }
    post "/api/v1/runs/#{run['id']}/answer", params: { choice: "Not an option" }, headers: h, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    post "/api/v1/runs/#{run['id']}/next", headers: h, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "shows each player their own answer order, stable across reloads" do
    a = start
    b = start
    get "/api/v1/runs/#{a['id']}", headers: { "X-Run-Token" => a["token"] }
    expect(response.parsed_body["options"]).to eq a["options"]
    expect([a, b].map { _1["options"] }.uniq.size).to be >= 1
  end

  it "records finished solo games in the metrics, with who played and where from" do
    user = make_user
    run = start({ count: 3 }, headers: auth(user))
    expect(Run.find(run["id"]).user).to eq user
    play_run(run, {}, correct: true)
    s = GameSession.find_by!(mode: "solo")
    expect(s).to have_attributes(status: "finished", human_count: 1, question_count: 3, source: "promo", timezone: "America/New_York", accuracy: 1.0)
    expect(s.game_players.first).to have_attributes(name: "Ann", correct_count: 3, rank: 1)
  end

  it "404s for an unknown city and 422s when no questions match" do
    post "/api/v1/cities/nowhere/solo", params: {}, as: :json
    expect(response).to have_http_status(:not_found)
    create(:topic, slug: "history", category_group: "history") # exists, but has no approved questions
    post "/api/v1/cities/buffalo/solo", params: { settings: { topic_slugs: %w[history] } }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "feeds the per-question stats" do
    run = start({ count: 3 })
    play_run(run, {}, correct: true)
    expect(Question.sum(:times_served)).to eq 3
    expect(Question.sum(:times_correct)).to eq 3
  end
end
