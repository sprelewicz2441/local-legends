require "rails_helper"

RSpec.describe Game::Room do
  let(:t0) { 1_000_000 }
  let!(:city) { seed_game_questions(count: 12) }
  let(:room_and_host) { described_class.create!(city_slug: "buffalo", host_name: "Maria", settings: { count: 3 }, now: t0) }
  let(:room) { room_and_host[0] }
  let(:host) { room_and_host[1] }

  def correct_for(room) = room.state["questions"][room.state["index"]]["correct"]
  def wrong_for(room) = room.state["questions"][room.state["index"]]["options"].find { _1 != correct_for(room) }

  def to_question(room, host, now)
    room.start!(host["id"], now: now)
    room.advance!(now: now + 3_000) # intro over
  end

  describe "lobby" do
    it "creates a room with a 4-char code and the host as first player" do
      expect(room.code).to match(/\A[A-HJ-NP-Z2-9]{4}\z/)
      expect(room.state["players"].keys).to eq [host["id"]]
      expect(room.state["settings"]).to include("count" => 3, "difficulty" => "mixed")
    end

    it "lets players join with names, rejects bad ones, and is case-insensitive on repeats" do
      expect(room.join!("Dev")["name"]).to eq "Dev"
      expect { room.join!("shit") }.to raise_error(Game::Error) { expect(_1.code).to eq :name_not_allowed }
      expect(room.join!("dev")["id"]).to eq room.state["players"].values.find { _1["name"] == "Dev" }["id"]
      expect(room.state["players"].size).to eq 2
    end

    it "only lets the host start, and needs approved questions" do
      dev = room.join!("Dev")
      expect { room.start!(dev["id"]) }.to raise_error(Game::Error) { expect(_1.code).to eq :not_host }
      Question.update_all(status: "draft")
      expect { room.start!(host["id"]) }.to raise_error(Game::Error) { expect(_1.code).to eq :no_questions }
    end

    it "only serves approved questions matching topics and difficulty" do
      other = create(:topic, slug: "history", category_group: "history")
      hard = create(:question, city: city, difficulty: 3, correct_answer: "H", wrong_answers: %w[x y z]).tap { _1.topics << other }
      create(:question, city: city, difficulty: 3, status: "draft", correct_answer: "D", wrong_answers: %w[x y z]).topics << other
      r, h = described_class.create!(city_slug: "buffalo", host_name: "Sam", settings: { topics: ["history"], difficulty: "hard", count: 10 })
      r.start!(h["id"])
      expect(r.state["questions"].map { _1["id"] }).to eq [hard.id]
    end
  end

  describe "a full game" do
    it "runs intro -> question -> reveal -> ... -> final on the server clock" do
      dev = room.join!("Dev")
      room.start!(host["id"], now: t0)
      expect(room.state["phase"]).to eq "intro"
      expect(room.advance!(now: t0 + 2_999)).to be false
      expect(room.advance!(now: t0 + 3_000)).to be true
      expect(room.state).to include("phase" => "question", "index" => 0, "deadline_at" => t0 + 13_000)

      3.times do |i|
        now = t0 + 3_000 + i * 18_000
        expect(room.state["phase"]).to eq "question"
        room.answer!(host["id"], correct_for(room), now: now + 2_000) # nobody else answers
        expect(room.advance!(now: now + 9_999)).to be false # dev hasn't answered, time remains
        room.advance!(now: now + 10_000) # deadline -> reveal
        expect(room.state["phase"]).to eq "reveal"
        room.advance!(now: now + 18_000) # reveal over
      end

      s = room.state
      expect(s["phase"]).to eq "final"
      expect(s["players"][host["id"]]["score"]).to eq((125 + 40) + (125 + 40 + 10) + (125 + 40 + 20)) # base 125 + speed 40 (2s of 10s) + streak 0/10/20
      expect(s["players"][dev["id"]]["score"]).to eq 0
      expect(Game::View.for_display(s)[:leaderboard].map { _1[:name] }).to eq %w[Maria Dev]
    end

    it "closes early once every connected player has answered" do
      room.set_connected!(host["id"], true)
      dev = room.join!("Dev"); room.set_connected!(dev["id"], true)
      to_question(room, host, t0)
      room.answer!(host["id"], correct_for(room), now: t0 + 4_000)
      expect(room.advance!(now: t0 + 4_001)).to be false
      room.answer!(dev["id"], wrong_for(room), now: t0 + 5_000)
      expect(room.advance!(now: t0 + 5_001)).to be true
      expect(room.state["phase"]).to eq "reveal"
    end

    it "rejects late, duplicate and invalid answers" do
      to_question(room, host, t0)
      expect { room.answer!(host["id"], "nonsense", now: t0 + 4_000) }.to raise_error(Game::Error) { expect(_1.code).to eq :invalid_choice }
      room.answer!(host["id"], correct_for(room), now: t0 + 4_000)
      expect { room.answer!(host["id"], correct_for(room), now: t0 + 5_000) }.to raise_error(Game::Error) { expect(_1.code).to eq :already_answered }
    end

    it "rejects an answer after the deadline" do
      to_question(room, host, t0)
      expect { room.answer!(host["id"], correct_for(room), now: t0 + 3_000 + 10_001) }.to raise_error(Game::Error) { expect(_1.code).to eq :too_late }
    end

    it "never exposes the correct answer in question-phase views" do
      dev = room.join!("Dev")
      to_question(room, host, t0)
      s = room.state
      [Game::View.for_player(s, host["id"]), Game::View.for_player(s, dev["id"]), Game::View.for_display(s)].each do |view|
        expect(view.to_json).not_to include("correct")
        expect(view[:options].sort).to eq s["questions"][0]["options"].sort
      end
    end

    it "shuffles per player, stably across reconnects" do
      players = %w[A B C D E F].map { room.join!(_1) }
      to_question(room, host, t0)
      s = room.state
      orders = players.map { Game::View.for_player(s, _1["id"])[:options] }
      expect(orders.uniq.size).to be > 1
      expect(Game::View.for_player(s, players[0]["id"])[:options]).to eq orders[0]
    end

    it "keeps a rejoining player's score and shows them their locked answer" do
      to_question(room, host, t0)
      room.answer!(host["id"], correct_for(room), now: t0 + 4_000)
      room.advance!(now: t0 + 13_000)
      score = room.state["players"][host["id"]]["score"]
      expect(score).to be > 0
      again = room.join!("maria") # same name, game in progress
      expect(again["id"]).to eq host["id"]
      expect(room.state["players"][host["id"]]["score"]).to eq score
      expect { room.join!("Newcomer") }.to raise_error(Game::Error) { expect(_1.code).to eq :game_started }
    end

    it "breaks ties by total answer time" do
      dev = room.join!("Dev")
      to_question(room, host, t0)
      allow(Game::Scoring).to receive(:bonus).and_return(0) # equal points, differing times
      room.answer!(host["id"], correct_for(room), now: t0 + 3_000 + 6_000)
      room.answer!(dev["id"], correct_for(room), now: t0 + 3_000 + 2_000)
      room.advance!(now: t0 + 13_000)
      expect(Game::View.for_display(room.state)[:results].map { _1[:points] }.uniq).to eq [125]
      expect(Game::View.leaderboard(room.state).map { _1[:name] }).to eq %w[Dev Maria]
    end

    it "records per-question stats" do
      dev = room.join!("Dev")
      to_question(room, host, t0)
      qid = room.state["questions"][0]["id"]
      room.answer!(host["id"], correct_for(room), now: t0 + 5_000)
      room.answer!(dev["id"], wrong_for(room), now: t0 + 6_000)
      room.advance!(now: t0 + 13_000)
      q = Question.find(qid)
      expect([q.times_served, q.times_correct]).to eq [2, 1]
      expect(q.percent_correct).to eq 50.0
    end

    it "shows per-question point deltas on reveal only, not on the final board" do
      room_and_host # create
      r, h = described_class.create!(city_slug: "buffalo", host_name: "Solo", settings: { count: 1 }, now: t0)
      r.start!(h["id"], now: t0)
      r.advance!(now: t0 + 3_000)
      r.answer!(h["id"], correct_for(r), now: t0 + 4_000)
      r.advance!(now: t0 + 13_000)
      expect(Game::View.for_display(r.state)[:leaderboard].first[:delta]).to be > 0
      r.advance!(now: t0 + 22_000)
      expect(r.state["phase"]).to eq "final"
      expect(Game::View.for_display(r.state)[:leaderboard].map { _1[:delta] }).to all(be_nil)
    end

    it "does not count bot answers in question stats" do
      room.add_bots!(2, accuracy: 1.0..1.0)
      room.start!(host["id"], now: t0)
      room.advance!(now: t0 + 3_000)
      qid = room.state["questions"][0]["id"]
      room.state["players"].each_value { |p| room.answer!(p["id"], correct_for(room), now: t0 + 5_000) }
      room.advance!(now: t0 + 6_000)
      expect(Question.find(qid).times_served).to eq 1 # just the human host
    end

    it "keeps the blurb and source link out of question views, and shows them on reveal" do
      q = Question.first
      q.update!(explanation: "Because of reasons.", source_url: "https://example.org/fact")
      r, h = described_class.create!(city_slug: "buffalo", host_name: "Solo", settings: { count: 12 }, now: t0)
      r.start!(h["id"], now: t0); r.advance!(now: t0 + 3_000)
      s = r.state
      expect(Game::View.for_player(s, h["id"]).to_json).not_to include("Because of reasons", "example.org")
      expect(Game::View.for_display(s).to_json).not_to include("Because of reasons", "example.org")
      r.advance!(now: t0 + 13_000)
      reveal = Game::View.for_player(r.state, h["id"])
      expected = r.state["questions"][0]
      expect(reveal[:explanation]).to eq expected["explanation"]
      expect(reveal[:source_url]).to eq expected["source_url"]
    end

    it "only passes http(s) source links to clients" do
      Question.update_all(source_url: "javascript:alert(1)", explanation: "x")
      r, h = described_class.create!(city_slug: "buffalo", host_name: "Solo", settings: { count: 1 }, now: t0)
      r.start!(h["id"], now: t0)
      expect(r.state["questions"][0]["source_url"]).to be_nil
    end

    it "reveals the correct answer and results only after close" do
      to_question(room, host, t0)
      room.answer!(host["id"], correct_for(room), now: t0 + 5_000)
      room.advance!(now: t0 + 13_000)
      view = Game::View.for_player(room.state, host["id"])
      expect(view).to include(phase: "reveal", correct: correct_for(room))
      expect(view[:result]).to include(correct: true)
    end
  end

  describe "rematch" do
    def play_through(room, host, t)
      room.start!(host["id"], now: t)
      room.advance!(now: t + 3_000)
      3.times do |i|
        now = t + 3_000 + i * 18_000
        room.answer!(host["id"], correct_for(room), now: now + 2_000)
        room.advance!(now: now + 10_000)
        room.advance!(now: now + 18_000)
      end
    end

    it "returns the same room, players and tokens to the lobby with scores wiped" do
      dev = room.join!("Dev")
      play_through(room, host, t0)
      expect(room.state["phase"]).to eq "final"
      expect(room.state["players"][host["id"]]["score"]).to be > 0

      room.rematch!(host["id"])
      s = room.state
      expect(s["phase"]).to eq "lobby"
      expect(s["players"].keys).to match_array [host["id"], dev["id"]]
      expect(s["players"][host["id"]]).to include("score" => 0, "correct" => 0, "streak" => 0, "token" => host["token"])
      expect(s).to include("index" => -1, "questions" => [], "answers" => {}, "rounds_played" => 1)
      expect(Game::View.for_player(s, host["id"])).to include(phase: "lobby", is_host: true)
    end

    it "is host-only and only after the final" do
      dev = room.join!("Dev")
      expect { room.rematch!(host["id"]) }.to raise_error(Game::Error) { expect(_1.code).to eq :wrong_phase }
      play_through(room, host, t0)
      expect { room.rematch!(dev["id"]) }.to raise_error(Game::Error) { expect(_1.code).to eq :not_host }
    end

    it "does not repeat questions while fresh ones remain, and records a new game session" do
      play_through(room, host, t0)
      first = room.state["questions"].map { _1["id"] }
      sessions = GameSession.count
      room.rematch!(host["id"])
      expect(GameSession.count).to eq sessions + 1
      expect(room.state["session_id"]).not_to eq GameSession.where(code: room.code).order(:id).first.id
      play_through(room, host, t0 + 100_000)
      expect(room.state["questions"].map { _1["id"] } & first).to be_empty
    end

    it "tops up with played questions when the pool is nearly spent" do
      Question.where.not(id: Question.limit(4).pluck(:id)).update_all(status: "draft")
      play_through(room, host, t0)
      room.rematch!(host["id"])
      room.start!(host["id"], now: t0 + 100_000)
      expect(room.state["questions"].size).to eq 3
    end
  end
end
