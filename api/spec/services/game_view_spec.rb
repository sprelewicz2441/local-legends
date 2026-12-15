require "rails_helper"

RSpec.describe Game::View do
  def player(id, name, **o) = { "id" => id, "name" => name, "score" => 0, "total_ms" => 0, "correct" => 0, "answered" => 0, "best_streak" => 0 }.merge(o.transform_keys(&:to_s))

  it "reports no movement when nobody changed places" do
    state = { "phase" => "reveal", "index" => 1,
              "players" => { "a" => player("a", "Ann", score: 300), "b" => player("b", "Ben", score: 350) },
              "results" => { "a" => { "points" => 200 }, "b" => { "points" => 100 } } }
    expect(described_class.leaderboard(state).map { [_1[:name], _1[:moved]] }).to eq [ [ "Ben", 0 ], [ "Ann", 0 ] ]
  end

  it "shows a move up when a player passes someone" do
    state = { "phase" => "reveal", "index" => 2,
              "players" => { "a" => player("a", "Ann", score: 400), "b" => player("b", "Ben", score: 350) },
              "results" => { "a" => { "points" => 250 }, "b" => { "points" => 100 } } }
    board = described_class.leaderboard(state)
    expect(board.first).to include(name: "Ann", rank: 1, moved: 1)
    expect(board.last).to include(name: "Ben", rank: 2, moved: -1)
  end

  it "hands out awards only when they mean something" do
    state = { "questions" => Array.new(10) { {} },
              "players" => { "a" => player("a", "Ann", correct: 7, answered: 10, total_ms: 30_000, best_streak: 5),
                             "b" => player("b", "Ben", correct: 4, answered: 10, total_ms: 60_000, best_streak: 2) } }
    awards = described_class.awards(state).to_h { [_1[:key], _1[:name]] }
    expect(awards).to eq("sharpshooter" => "Ann", "streak" => "Ann", "fast" => "Ann")
    none = { "questions" => Array.new(10) { {} }, "players" => { "a" => player("a", "Ann") } }
    expect(described_class.awards(none)).to eq []
  end
end
