require "rails_helper"

RSpec.describe Game::Deal do
  let!(:city) { seed_game_questions(count: 1) }
  let(:topic) { Topic.first }

  before do
    Question.destroy_all
    { 1 => 8, 2 => 14, 3 => 14 }.each do |level, n|
      n.times { |i| create(:question, city: city, prompt: "L#{level}-#{i}?", correct_answer: "R", wrong_answers: %w[a b c], difficulty: level).topics << topic }
    end
  end

  let(:scope) { Question.approved.for_city(city) }

  it "splits a count across easy, medium and hard by largest remainder" do
    expect(described_class.quotas(5)).to eq({ 1 => 2, 2 => 2, 3 => 1 })
    expect(described_class.quotas(10)).to eq({ 1 => 3, 2 => 5, 3 => 2 })
    expect(described_class.quotas(3)).to eq({ 1 => 1, 2 => 1, 3 => 1 })
    expect(described_class.quotas(1).values.sum).to eq 1
    (1..30).each { |n| expect(described_class.quotas(n).values.sum).to eq n }
  end

  it "plays a mixed game easy to hard, ending on a hard question" do
    10.times do
      picked = described_class.pick(scope, 10, mixed: true)
      levels = picked.map(&:difficulty)
      expect(levels).to eq levels.sort
      expect(levels.tally).to eq({ 1 => 3, 2 => 5, 3 => 2 })
      expect(picked.map(&:id).uniq.size).to eq 10
    end
  end

  it "fills in from other levels when one runs short" do
    Question.where(difficulty: 1).limit(7).destroy_all # one easy question left
    picked = described_class.pick(scope, 10, mixed: true)
    expect(picked.size).to eq 10
    expect(picked.map(&:difficulty)).to eq picked.map(&:difficulty).sort
  end

  it "is a plain random pick when one difficulty was chosen" do
    picked = described_class.pick(scope.with_difficulty([ 3 ]), 6, mixed: false)
    expect(picked.map(&:difficulty).uniq).to eq [ 3 ]
    expect(picked.size).to eq 6
  end

  it "prefers questions not recently played, and falls back to them when needed" do
    played = scope.limit(30).pluck(:id) # all but 6
    fresh_ids = scope.pluck(:id) - played
    picked = described_class.pick(scope, 6, mixed: false, avoid: played)
    expect(picked.map(&:id)).to match_array fresh_ids
    expect(described_class.pick(scope, 10, mixed: false, avoid: played).size).to eq 10
  end

  it "gives Solo and Challenge the same curve" do
    ids = Run.draw_questions(city, { "count" => 10, "difficulty" => "mixed" })
    levels = Question.where(id: ids).index_by(&:id).values_at(*ids).map(&:difficulty)
    expect(levels).to eq levels.sort
  end
end
