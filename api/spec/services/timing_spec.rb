require "rails_helper"

RSpec.describe Game::Timing do
  let(:opts) { %w[Alpha Bravo Charlie Delta] } # 4 words

  it "leaves short questions at the base time" do
    expect(described_class.limit_ms("Which river?", opts, 10_000)).to eq 10_000
    expect(described_class.limit_ms("A " * 10, opts, 10_000)).to eq 10_000 # 14 words exactly: still free
  end

  it "adds 0.3 s for every word past 14, counting the prompt and all options" do
    prompt = Array.new(16, "word").join(" ") # 16 + 4 = 20 words, 6 over
    expect(described_class.reading_words(prompt, opts)).to eq 20
    expect(described_class.limit_ms(prompt, opts, 10_000)).to eq 11_800
  end

  it "caps the extra time at 6 seconds" do
    expect(described_class.limit_ms(Array.new(80, "w").join(" "), opts, 10_000)).to eq 16_000
  end

  it "scales from whatever base time the game uses" do
    expect(described_class.limit_ms(Array.new(16, "w").join(" "), opts, 5_000)).to eq 6_800
  end
end

RSpec.describe "a long question's own clock" do
  let(:long_prompt) { (%w[word] * 24).join(" ") + "?" } # 25 words + 4 short options = 29 reading words

  it "gives a Party question reading time, and scores speed against that time" do
    city = seed_game_questions(count: 1)
    Question.destroy_all
    create(:question, city: city, prompt: long_prompt, correct_answer: "Yes", wrong_answers: %w[a b c], difficulty: 2).topics << Topic.first
    room, host = Game::Room.create!(city_slug: "buffalo", host_name: "Maria", settings: { count: 1 }, now: 1_000_000)
    room.start!(host["id"], now: 1_000_000)
    room.advance!(now: 1_003_000)
    s = room.state
    limit = Game::Timing.limit_ms(long_prompt, s["questions"][0]["options"], 10_000)
    expect(limit).to be > 10_000
    expect(s["deadline_at"]).to eq 1_003_000 + limit
    expect(Game::View.for_player(s, host["id"])[:question_ms]).to eq limit
    room.answer!(host["id"], "Yes", now: 1_003_000 + limit / 2) # half the question's own time
    room.advance!(now: 1_003_000 + limit)
    expect(room.state["results"][host["id"]]["bonus"]).to eq 25 # half of the 50-point speed bonus, not a smaller share of 10 s
  end

  it "gives a Solo question the same reading time, and holds the player to it" do
    city = seed_game_questions(count: 1)
    Question.destroy_all
    create(:question, city: city, prompt: long_prompt, correct_answer: "Yes", wrong_answers: %w[a b c], difficulty: 2).topics << Topic.first
    freeze_time do
      run = Run.begin!(city: city, kind: "solo", settings: { "count" => 1 })
      view = run.view
      expect(view[:question_ms]).to be > 10_000
      expect(view[:deadline_at]).to eq (Time.current.to_f * 1000).to_i + view[:question_ms]
      travel 11.seconds # past the old 10 s, still inside this question's time
      expect(run.reload.view[:phase]).to eq "question"
      travel 20.seconds
      expect(run.reload.view[:phase]).to eq "reveal" # missed: scored as unanswered
    end
  end
end
