require "rails_helper"

RSpec.describe "Challenge a friend" do
  include ActiveJob::TestHelper

  let!(:city) { seed_game_questions(count: 60) }
  let(:ann) { make_user("ann@example.com", name: "Ann") }
  let(:ben) { make_user("ben@example.com", name: "Ben") }
  let(:cat) { make_user("cat@example.com", name: "Cat") }

  def create_challenge(user, **over)
    post "/api/v1/cities/buffalo/challenges", params: { rounds_total: 3, questions_per_round: 3 }.merge(over), headers: auth(user), as: :json
    response.parsed_body
  end

  def accept(user, token)
    post "/api/v1/challenges/#{token}/accept", headers: auth(user), as: :json
    response.parsed_body
  end

  def view(user, token)
    get "/api/v1/challenges/#{token}", headers: user ? auth(user) : {}
    response.parsed_body
  end

  # One player's whole turn in round n.
  def take_turn(user, token, n, correct:, think: 2.seconds)
    post "/api/v1/challenges/#{token}/rounds/#{n}/start", headers: auth(user), as: :json
    expect(response).to have_http_status(:ok), response.body
    play_run(response.parsed_body, {}, correct: correct, think: think)
  end

  def mails = ActionMailer::Base.deliveries.map { [_1.to, _1.subject] }

  before do
    ActionMailer::Base.deliveries.clear
    freeze_time # answer times are measured to the millisecond
  end

  describe "setting up" do
    it "needs an account" do
      post "/api/v1/cities/buffalo/challenges", params: {}, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it "creates a match with round 1 dealt, a share token, and (optionally) emails an invite" do
      c = perform_enqueued_jobs { create_challenge(ann, rounds_total: 5, questions_per_round: 7, invite_email: "Friend@Example.com") }
      expect(response).to have_http_status(:created)
      expect(c).to include("status" => "open", "rounds_total" => 5, "questions_per_round" => 7, "you" => "creator", "my_turn" => true, "wins_needed" => 3)
      expect(c["token"].size).to be >= 10
      expect(c["rounds"].size).to eq 1
      expect(c["rounds"][0]["total"]).to eq 7
      expect(mails).to include([["friend@example.com"], "Ann challenged you to Local Legends"])
      expect(ActionMailer::Base.deliveries.last.text_part.body.decoded).to include("/buffalo/c/#{c['token']}")
    end

    it "lets the creator pick rounds (1, 3 or 5) and 3 to 15 questions per round only" do
      create_challenge(ann, rounds_total: 4)
      expect(response).to have_http_status(:unprocessable_content)
      create_challenge(ann, questions_per_round: 2)
      expect(response).to have_http_status(:unprocessable_content)
      create_challenge(ann, questions_per_round: 16)
      expect(response).to have_http_status(:unprocessable_content)
      create_challenge(ann, rounds_total: 1, questions_per_round: 15)
      expect(response).to have_http_status(:created)
    end

    it "shows anyone with the link a preview, without the questions, and tells a stranger they can accept" do
      c = create_challenge(ann)
      p = view(nil, c["token"])
      expect(p).to include("status" => "open", "can_accept" => false, "you" => nil)
      expect(p["creator"]["name"]).to eq "Ann"
      expect(p.keys).not_to include("rounds", "my_turn")
      expect(view(ben, c["token"])["can_accept"]).to be true
      get "/api/v1/challenges/nope"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "accepting" do
    it "pairs the first friend who accepts, notifies the creator, and blocks everyone else" do
      c = create_challenge(ann)
      perform_enqueued_jobs { accepted = accept(ben, c["token"]); expect(accepted).to include("status" => "active", "you" => "opponent") }
      expect(mails).to include([["ann@example.com"], "Ben accepted your challenge"])
      accept(cat, c["token"])
      expect(response).to have_http_status(:unprocessable_content)
      accept(ann, c["token"])
      expect(response).to have_http_status(:unprocessable_content)
      expect(accept(ben, c["token"])["status"]).to eq "active" # accepting twice is harmless
      expect(view(cat, c["token"]).keys).not_to include("rounds")
    end

    it "lets the creator cancel only while nobody has accepted, and the friend sees it's gone" do
      c = create_challenge(ann)
      post "/api/v1/challenges/#{c['token']}/cancel", headers: auth(ben), as: :json
      expect(response).to have_http_status(:forbidden)
      post "/api/v1/challenges/#{c['token']}/cancel", headers: auth(ann), as: :json
      expect(response.parsed_body["status"]).to eq "cancelled"
      accept(ben, c["token"])
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "expires an open challenge after 7 days" do
      c = create_challenge(ann)
      travel 8.days
      expect(view(ben, c["token"])).to include("status" => "expired", "can_accept" => false)
    end
  end

  describe "playing" do
    it "lets the creator play round 1 before anyone accepts, but not the friend" do
      c = create_challenge(ann)
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ben), as: :json
      expect(response).to have_http_status(:forbidden)
      done = take_turn(ann, c["token"], 1, correct: true)
      expect(done["summary"]["correct_count"]).to eq 3
      accept(ben, c["token"])
      expect(view(ben, c["token"])["my_turn"]).to be true
    end

    it "gives both players the same questions in a round, then new ones next round" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ann), as: :json
      a = Run.find(response.parsed_body["id"])
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ben), as: :json
      b = Run.find(response.parsed_body["id"])
      expect(a.question_ids).to eq b.question_ids
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ann), as: :json # resuming returns the same run
      expect(response.parsed_body["id"]).to eq a.id
      take_turn(ann, c["token"], 1, correct: true)
      take_turn(ben, c["token"], 1, correct: false)
      r2 = Challenge.find_by!(token: c["token"]).rounds.find_by!(number: 2)
      expect(r2.question_ids & a.question_ids).to be_empty
    end

    it "emails the other player when it's their turn, and hides the opponent's score until the round is settled" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      perform_enqueued_jobs { take_turn(ann, c["token"], 1, correct: true) }
      expect(mails).to include([["ben@example.com"], "Your turn: Ann played round 1"])
      seen = view(ben, c["token"])["rounds"][0]
      expect(seen).to include("they_done" => true, "their_score" => nil, "you_done" => false)
      expect(view(ann, c["token"])["rounds"][0]).to include("you_done" => true, "your_score" => be > 0, "they_done" => false)
      expect(view(ben, c["token"])["my_turn"]).to be true
      expect(view(ann, c["token"])["my_turn"]).to be false
    end
  end

  describe "scoring a match" do
    def play_round(token, n, ann_correct:, ben_correct:)
      take_turn(ann, token, n, correct: ann_correct)
      take_turn(ben, token, n, correct: ben_correct)
    end

    it "ends 2-0 as soon as someone has a majority, tells both players, and records it in the metrics" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      perform_enqueued_jobs do
        play_round(c["token"], 1, ann_correct: true, ben_correct: false)
        expect(mails).to include([["ann@example.com", "ben@example.com"], "Round 1 is done. Round 2 is ready"])
        play_round(c["token"], 2, ann_correct: true, ben_correct: false)
      end
      done = view(ann, c["token"])
      expect(done).to include("status" => "finished", "your_wins" => 2, "their_wins" => 0, "winner" => { "id" => ann.id, "name" => "Ann" })
      expect(done["rounds"].size).to eq 2
      expect(done["rounds"][0]).to include("your_score" => be > 0, "their_score" => 0, "winner_id" => ann.id)
      expect(mails.last).to eq [["ann@example.com", "ben@example.com"], "Ann won the match"]
      post "/api/v1/challenges/#{c['token']}/rounds/3/start", headers: auth(ben), as: :json
      expect(response).to have_http_status(:unprocessable_content)

      s = GameSession.find_by!(mode: "challenge")
      expect(s).to have_attributes(status: "finished", human_count: 2, winner_name: "Ann", tied: false)
      expect(s.game_players.order(:rank).pluck(:name, :rank, :winner)).to eq [["Ann", 1, true], ["Ben", 2, false]]
    end

    it "goes the distance at 1-1 and Ben can win round 3" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      play_round(c["token"], 1, ann_correct: true, ben_correct: false)
      play_round(c["token"], 2, ann_correct: false, ben_correct: true)
      expect(view(ann, c["token"])).to include("status" => "active", "your_wins" => 1, "their_wins" => 1)
      play_round(c["token"], 3, ann_correct: false, ben_correct: true)
      expect(view(ben, c["token"])).to include("status" => "finished", "your_wins" => 2, "winner" => { "id" => ben.id, "name" => "Ben" })
    end

    it "breaks a tied round by who answered faster, and calls an identical round a draw" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      take_turn(ann, c["token"], 1, correct: true, think: 4.seconds)
      take_turn(ben, c["token"], 1, correct: true, think: 4.seconds)
      expect(Challenge.find_by!(token: c["token"]).rounds.find_by(number: 1).winner_id).to be_nil # same score, same time

      c2 = create_challenge(ann, rounds_total: 1)
      accept(ben, c2["token"])
      take_turn(ann, c2["token"], 1, correct: true, think: 6.seconds)
      take_turn(ben, c2["token"], 1, correct: true, think: 1.second)
      expect(view(ann, c2["token"])).to include("status" => "finished", "winner" => { "id" => ben.id, "name" => "Ben" })
    end

    it "deals a tiebreak round when the planned rounds end level" do
      c = create_challenge(ann, rounds_total: 1)
      accept(ben, c["token"])
      take_turn(ann, c["token"], 1, correct: true, think: 4.seconds)
      take_turn(ben, c["token"], 1, correct: true, think: 4.seconds)
      v = view(ann, c["token"])
      expect(v["status"]).to eq "active"
      expect(v["rounds"].map { _1["number"] }).to eq [1, 2]
      take_turn(ann, c["token"], 2, correct: true, think: 1.second)
      take_turn(ben, c["token"], 2, correct: false)
      expect(view(ann, c["token"])).to include("status" => "finished", "winner" => { "id" => ann.id, "name" => "Ann" })
    end
  end

  describe "deadlines" do
    it "gives the round to whoever played when the other runs out of time, then deals the next round" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      take_turn(ann, c["token"], 1, correct: true)
      travel 25.hours
      v = view(ben, c["token"])
      expect(v["rounds"][0]).to include("status" => "done", "winner_id" => ann.id, "you_done" => false)
      expect(v).to include("their_wins" => 1, "status" => "active")
      expect(v["rounds"].size).to eq 2
      expect(v["rounds"][1]["deadline_at"]).to be_present
    end

    it "calls a round with no plays a draw and keeps going, and won't let a player start a closed round" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      travel 25.hours
      v = view(ann, c["token"])
      expect(v["rounds"][0]).to include("status" => "done", "winner_id" => nil)
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ann), as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "forfeits a half-finished turn too" do
      c = create_challenge(ann)
      accept(ben, c["token"])
      take_turn(ann, c["token"], 1, correct: false)
      post "/api/v1/challenges/#{c['token']}/rounds/1/start", headers: auth(ben), as: :json # starts but never finishes
      travel 25.hours
      expect(view(ben, c["token"])["rounds"][0]).to include("status" => "done", "winner_id" => ann.id)
    end
  end

  describe "nudging and my games" do
    it "lets a player nudge, at most every 6 hours, only in an active match" do
      c = create_challenge(ann)
      post "/api/v1/challenges/#{c['token']}/nudge", headers: auth(ann), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      accept(ben, c["token"])
      perform_enqueued_jobs { post "/api/v1/challenges/#{c['token']}/nudge", headers: auth(ann), as: :json }
      expect(response).to have_http_status(:no_content)
      expect(mails).to include([["ben@example.com"], "Ann is waiting for your turn"])
      post "/api/v1/challenges/#{c['token']}/nudge", headers: auth(ann), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      travel 7.hours
      post "/api/v1/challenges/#{c['token']}/nudge", headers: auth(ann), as: :json
      expect(response).to have_http_status(:no_content)
      post "/api/v1/challenges/#{c['token']}/nudge", headers: auth(cat), as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "lists my matches (my turn first) and my solo history" do
      c1 = create_challenge(ann)
      accept(ben, c1["token"])
      take_turn(ben, c1["token"], 1, correct: true) # now it's Ann's turn
      c2 = create_challenge(ann)
      accept(ben, c2["token"])
      take_turn(ann, c2["token"], 1, correct: true) # Ann waiting on Ben
      post "/api/v1/cities/buffalo/solo", params: { settings: { count: 3 } }, headers: auth(ann), as: :json
      play_run(response.parsed_body, {}, correct: true)

      get "/api/v1/me/games", headers: auth(ann)
      body = response.parsed_body
      expect(body["challenges"].map { [_1["token"], _1["my_turn"]] }).to eq [[c1["token"], true], [c2["token"], false]]
      expect(body["solo"]).to include("played" => 1)
      expect(body["solo"]["best"]).to include("correct" => 3)
      history = body["history"]
      expect(history.map { _1["mode"] }).to include("Solo", a_string_starting_with("Challenge vs"))
      solo = history.find { _1["kind"] == "solo" }
      expect(solo).to include("score" => be > 0, "total" => 3, "reviewable" => true)
      waiting = history.find { _1["kind"] == "challenge" && !_1["reviewable"] }
      expect(waiting).to be_present
      get "/api/v1/me/runs/#{solo['id']}", headers: auth(ann)
      expect(response.parsed_body["summary"]["answers"].size).to eq 3
      expect(response.parsed_body["summary"]["answers"].first).to include("prompt", "correct_answer", "choice")
      get "/api/v1/me/runs/#{waiting['id']}", headers: auth(ann)
      expect(response).not_to have_http_status(:ok)
      get "/api/v1/me/runs/#{solo['id']}", headers: auth(ben)
      expect(response).to have_http_status(:not_found)
      get "/api/v1/me/games"
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
