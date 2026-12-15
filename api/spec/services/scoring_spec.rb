require "rails_helper"

RSpec.describe Game::Scoring do
  def score(**o) = described_class.score(correct: true, difficulty: 2, elapsed_ms: 0, limit_ms: 10_000, **o)

  it "gives base + full bonus for an instant correct answer" do
    expect(score).to eq(base: 125, bonus: 50, streak_bonus: 0, multiplier: 1, points: 175)
  end
  it "shrinks the bonus linearly to zero at the deadline" do
    expect(score(elapsed_ms: 5_000)[:bonus]).to eq 25
    expect(score(elapsed_ms: 10_000)[:bonus]).to eq 0
    expect(score(elapsed_ms: 99_999)[:bonus]).to eq 0
  end
  it "scores harder questions higher" do
    expect([1, 2, 3].map { described_class.base(_1) }).to eq [100, 125, 150]
  end
  it "gives nothing for a wrong answer" do
    expect(described_class.score(correct: false, difficulty: 3, elapsed_ms: 0, limit_ms: 10_000)[:points]).to eq 0
  end

  it "adds 10 per answer already in a row, capped at 40" do
    expect(score(streak_before: 1)[:points]).to eq 185
    expect(score(streak_before: 3)[:streak_bonus]).to eq 30
    expect(score(streak_before: 9)[:streak_bonus]).to eq 40
  end
  it "doubles everything on the double-points question" do
    expect(score(streak_before: 2, double: true)[:points]).to eq((125 + 50 + 20) * 2)
  end
  it "only has a double round in games of five or more questions" do
    expect(described_class.double?(2, 3)).to be false
    expect(described_class.double?(4, 5)).to be true
    expect(described_class.double?(3, 5)).to be false
  end
end
