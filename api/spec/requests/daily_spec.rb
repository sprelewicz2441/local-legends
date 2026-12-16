require "rails_helper"

RSpec.describe "Daily challenge" do
  let!(:city) { seed_game_questions(count: 1) } # keeps Buffalo and a topic around
  let(:topic) { Topic.find_by!(slug: "food") }
  let(:day) { Time.find_zone!("America/New_York").local(2026, 12, 20, 12) }

  before do
    Question.destroy_all
    { 1 => 4, 2 => 4, 3 => 3 }.each do |level, n|
      n.times { |i| create(:question, city: city, prompt: "L#{level}-#{i}?", correct_answer: "R#{level}#{i}", wrong_answers: %w[a b c], difficulty: level).topics << topic }
    end
    travel_to day
  end

  def info(headers: {}) = get("/api/v1/cities/buffalo/daily", headers: headers) && response.parsed_body
  def start(headers: {}) = post("/api/v1/cities/buffalo/daily/start", params: { visitor: { source: "share-daily" } }, headers: headers, as: :json) && response.parsed_body

  def play_through(run, right: true)
    token = { "X-Run-Token" => run["token"] }
    run["total"].times do
      view = get("/api/v1/runs/#{run['id']}", headers: token) && response.parsed_body
      q = Question.find_by!(prompt: view["prompt"])
      choice = right ? q.correct_answer : (q.options - [ q.correct_answer ]).first
      post "/api/v1/runs/#{run['id']}/answer", params: { choice: choice }, headers: token, as: :json
      post "/api/v1/runs/#{run['id']}/next", headers: token, as: :json
    end
    get "/api/v1/runs/#{run['id']}", headers: token
    response.parsed_body
  end

  it "numbers the day, says when it resets, and needs no sign-in" do
    expect(info).to include("number" => 6, "count" => 5, "players" => 0, "streak" => nil, "run" => nil, "date" => "2026-12-20")
    midnight = Time.find_zone!("America/New_York").local(2026, 12, 21)
    expect(info["next_at"]).to eq (midnight.to_f * 1000).to_i
  end

  it "deals the same five questions, easy to hard, to everyone for the day" do
    a = start
    expect(response).to have_http_status(:created)
    expect(a).to include("kind" => "daily", "total" => 5)
    b = start
    ids = ->(r) { Run.find(r["id"]).question_ids }
    expect(ids.(a)).to eq ids.(b)
    expect(Question.where(id: ids.(a)).sort_by { ids.(a).index(_1.id) }.map(&:difficulty)).to eq [ 1, 1, 2, 2, 3 ]
  end

  it "keeps the day's set even when new questions are approved" do
    first = Run.find(start["id"]).question_ids
    create(:question, city: city, difficulty: 1, correct_answer: "New", wrong_answers: %w[a b c]).topics << topic
    expect(Run.find(start["id"]).question_ids).to eq first
  end

  it "changes the set on another day" do
    today = Run.find(start["id"]).question_ids
    travel_to day + 1.day
    expect(Run.find(start["id"]).question_ids).not_to eq today
  end

  it "makes the last question worth double, like other five-question games" do
    run = start
    expect(Game::Scoring.double?(4, run["total"])).to be true
    final = play_through(run)
    expect(final["phase"]).to eq "finished"
    expect(final["summary"]["correct_count"]).to eq 5
  end

  it "gives a signed-in player one run a day, a streak, and a place in the standings" do
    user = User.create!(email: "dan@example.com", display_name: "Dan")
    auth = { "Authorization" => "Bearer #{user.generate_token_for(:session)}" }
    run = start(headers: auth)
    expect(start(headers: auth)["id"]).to eq run["id"]
    expect(response).to have_http_status(:ok)
    final = play_through(run)
    expect(final["daily"]).to include("number" => 6, "players" => 1, "streak" => 1, "beat_pct" => nil)
    expect(final["daily"]["top"]).to eq [ { "name" => "Dan", "score" => final["score"] } ]
    expect(info(headers: auth)).to include("streak" => 1, "players" => 1)
    expect(info(headers: auth)["run"]).to include("id" => run["id"], "phase" => "finished")

    travel_to day + 1.day
    play_through(start(headers: auth))
    expect(info(headers: auth)["streak"]).to eq 2
    travel_to day + 3.days # missed a day
    expect(info(headers: auth)["streak"]).to eq 0
  end

  it "hides the percentile until enough other people have played" do
    play_through(start)
    expect(play_through(start)["daily"]).to include("players" => 2, "beat_pct" => nil)
  end

  it "only shows how you compare once enough other people have played" do
    11.times do |i|
      u = User.create!(email: "p#{i}@example.com", display_name: "P#{i}")
      play_through(start(headers: { "Authorization" => "Bearer #{u.generate_token_for(:session)}" }), right: i.odd?)
    end
    me = play_through(start) # anonymous, all right: ties the 5 who got everything right, beats the 6 who missed everything
    expect(me["daily"]).to include("players" => 12, "beat_pct" => 54) # 6 of the 11 others, ties don't count
  end

  it "counts finished dailies as their own mode in the metrics" do
    play_through(start)
    expect(GameSession.where(mode: "daily").count).to eq 1
    expect(GameSession.find_by(mode: "daily")).to have_attributes(source: "share-daily", status: "finished")
  end
end
