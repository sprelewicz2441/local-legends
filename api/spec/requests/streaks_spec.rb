require "rails_helper"

RSpec.describe "Streaks and the double-points question" do
  let!(:city) { seed_game_questions(count: 30) }

  before { freeze_time }

  def start(count)
    post "/api/v1/cities/buffalo/solo", params: { settings: { count: count } }, as: :json
    response.parsed_body
  end

  def answer(run, correct:)
    q = Question.find_by!(prompt: run["prompt"])
    post "/api/v1/runs/#{run['id']}/answer", params: { choice: correct ? q.correct_answer : q.wrong_answers.first },
                                             headers: { "X-Run-Token" => run["token"] }, as: :json
    response.parsed_body
  end

  def next_q(run)
    post "/api/v1/runs/#{run['id']}/next", headers: { "X-Run-Token" => run["token"] }, as: :json
    response.parsed_body
  end

  it "adds a growing streak bonus, resets it on a miss, and doubles the last question" do
    run = start(5)
    results = []
    [ true, true, false, true, true ].each do |ok|
      expect(run["double"]).to eq(run["index"] == 4)
      revealed = answer(run, correct: ok)
      results << revealed["result"]
      run = next_q(revealed)
    end
    expect(results.map { _1["streak_bonus"] }).to eq [ 0, 10, 0, 0, 10 ]
    expect(results.map { _1["streak"] }).to eq [ 1, 2, 0, 1, 2 ]
    expect(results.map { _1["multiplier"] }).to eq [ 1, 1, 1, 1, 2 ]
    expect(results.last["points"]).to eq((results.last["base"] + results.last["bonus"] + 10) * 2)
  end

  it "has no double round in a short game" do
    run = start(3)
    3.times do
      expect(run["double"]).to be false
      run = next_q(answer(run, correct: true))
    end
  end
end
