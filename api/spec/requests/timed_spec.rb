require "rails_helper"

RSpec.describe "Timed mode" do
  include ActiveJob::TestHelper

  let!(:city) { seed_game_questions(count: 30) }
  let(:ann) { make_user("ann@example.com", name: "Ann") }
  let(:ben) { make_user("ben@example.com", name: "Ben") }

  before do
    ActionMailer::Base.deliveries.clear
    freeze_time
  end

  def start_solo(seconds = 60, headers: {})
    post "/api/v1/cities/buffalo/solo", params: { settings: { format: "timed", time_limit_s: seconds } }, headers: headers, as: :json
    response.parsed_body
  end

  def answer(run, correct:)
    q = Question.find_by!(prompt: run["prompt"])
    choice = correct ? q.correct_answer : q.wrong_answers.first
    post "/api/v1/runs/#{run['id']}/answer", params: { choice: choice }, headers: { "X-Run-Token" => run["token"] }, as: :json
    response.parsed_body
  end

  def fetch(run)
    get "/api/v1/runs/#{run['id']}", headers: { "X-Run-Token" => run["token"] }
    response.parsed_body
  end

  describe "solo" do
    it "starts one clock for the whole run, with every question dealt up front" do
      run = start_solo(120)
      expect(response).to have_http_status(:created)
      expect(run).to include("phase" => "question", "timed" => true, "question_ms" => 120_000)
      expect(run["deadline_at"]).to eq(((Time.current + 120.seconds).to_f * 1000).to_i)
      expect(Run.last.total).to eq 30 # all the questions there are, capped at the pool size
      expect(run.keys).not_to include("correct", "explanation")
    end

    it "only accepts the offered time limits" do
      post "/api/v1/cities/buffalo/solo", params: { settings: { format: "timed", time_limit_s: 45 } }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "goes straight to the next question after an answer, reporting how the last one went" do
      run = start_solo
      travel 3.seconds
      nxt = answer(run, correct: true)
      expect(nxt).to include("phase" => "question", "index" => 1, "correct_count" => 1)
      expect(nxt["previous"]).to include("correct" => true, "points" => be >= 100)
      expect(nxt["deadline_at"]).to eq run["deadline_at"] # same overall clock
    end

    it "costs nothing to get one wrong" do
      run = start_solo
      nxt = answer(run, correct: false)
      expect(nxt).to include("score" => 0, "correct_count" => 0, "index" => 1, "phase" => "question")
      expect(nxt["previous"]).to include("correct" => false, "points" => 0)
      nxt = answer(nxt, correct: true)
      expect(nxt["score"]).to be >= 100
    end

    it "pays a small bonus for harder questions and none for speed" do
      Question.order(:id).limit(10).update_all(difficulty: 1)
      Question.order(:id).offset(10).limit(10).update_all(difficulty: 2)
      Question.order(:id).offset(20).update_all(difficulty: 3)
      run = start_solo
      points = []
      8.times do
        q = Question.find_by!(prompt: run["prompt"])
        travel(q.difficulty.seconds) # different thinking times must not matter
        run = answer(run, correct: true)
        points << [ q.difficulty, run["previous"]["points"] ]
      end
      expect(points.uniq.sort).to include([ 1, 100 ]).or include([ 2, 105 ]).or include([ 3, 110 ])
      points.each { |d, pts| expect(pts).to eq({ 1 => 100, 2 => 105, 3 => 110 }.fetch(d)) }
    end

    it "ends when the time is up, counting only what was answered in time" do
      run = start_solo(60)
      3.times { run = answer(run, correct: true) }
      travel 59.seconds
      expect(fetch(run)["phase"]).to eq "question" # still inside the minute
      travel 5.seconds
      done = fetch(run)
      expect(done["phase"]).to eq "finished"
      expect(done["summary"]).to include("correct_count" => 3, "total" => 3, "timed" => true, "time_limit_s" => 60)
    end

    it "rejects answers that arrive after the clock (and its short grace period) ran out" do
      run = start_solo(60)
      travel 70.seconds
      answer(run, correct: true)
      expect(response).to have_http_status(:unprocessable_content)
      expect(fetch(run)["summary"]).to include("correct_count" => 0, "total" => 0)
    end

    it "finishes early when the questions run out" do
      run = start_solo(300)
      30.times { run = answer(run, correct: true) }
      expect(run["phase"]).to eq "finished"
      expect(run["summary"]["correct_count"]).to eq 30
    end

    it "shows up in the metrics with the number actually answered" do
      run = start_solo(60)
      2.times { run = answer(run, correct: true) }
      travel 70.seconds
      fetch(run)
      expect(GameSession.where(mode: "solo").last.question_count).to eq 2
    end
  end

  describe "challenge" do
    def create_timed(user, **over)
      post "/api/v1/cities/buffalo/challenges", params: { format: "timed", time_limit_seconds: 120, rounds_total: 1 }.merge(over), headers: auth(user), as: :json
      response.parsed_body
    end

    def play_timed(user, token, right:)
      post "/api/v1/challenges/#{token}/rounds/1/start", headers: auth(user), as: :json
      run = response.parsed_body
      right.times { run = answer(run, correct: true) }
      travel 130.seconds
      fetch(run)
    end

    it "is created with a time limit instead of a question count" do
      c = create_timed(ann)
      expect(response).to have_http_status(:created)
      expect(c).to include("format" => "timed", "time_limit_seconds" => 120, "rounds_total" => 1)
      expect(ChallengeRound.last.question_ids.size).to eq 30
    end

    it "needs one of the offered time limits" do
      create_timed(ann, time_limit_seconds: 7)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "is won by whoever answers more right in their time" do
      c = create_timed(ann)
      post "/api/v1/challenges/#{c['token']}/accept", headers: auth(ben), as: :json
      play_timed(ann, c["token"], right: 5)
      play_timed(ben, c["token"], right: 3)
      done = Challenge.find_by!(token: c["token"])
      expect(done.status).to eq "finished"
      expect(done.winner).to eq ann
    end

    it "calls it a draw round when both are level, then plays a tiebreak" do
      c = create_timed(ann)
      post "/api/v1/challenges/#{c['token']}/accept", headers: auth(ben), as: :json
      play_timed(ann, c["token"], right: 2)
      play_timed(ben, c["token"], right: 2)
      ch = Challenge.find_by!(token: c["token"])
      expect(ch.status).to eq "active"
      expect(ch.rounds.count).to eq 2
    end

    it "settles the round when a player walks away and their clock runs out, so the other player isn't left waiting" do
      c = create_timed(ann)
      post "/api/v1/challenges/#{c['token']}/accept", headers: auth(ben), as: :json
      play_timed(ann, c["token"], right: 1)

      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ben), as: :json
      run = response.parsed_body
      2.times { run = answer(run, correct: true) }
      expect(Challenge.find_by!(token: c["token"]).status).to eq "active" # Ben is still playing

      travel 125.seconds # his clock ends; he never opens the app again
      get "/api/v1/challenges/#{c['token']}", headers: auth(ann)
      expect(response.parsed_body).to include("status" => "finished")
      expect(Challenge.find_by!(token: c["token"]).winner).to eq ben # 2 right beats 1
    end
  end
end
