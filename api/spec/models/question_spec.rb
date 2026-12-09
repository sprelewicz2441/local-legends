require "rails_helper"

RSpec.describe Question do
  it { expect(build(:question)).to be_valid }

  it "needs exactly 3 distinct wrong answers" do
    expect(build(:question, wrong_answers: %w[a b])).not_to be_valid
    expect(build(:question, wrong_answers: %w[a a b])).not_to be_valid
    expect(build(:question, wrong_answers: ["Right", "b", "c"])).not_to be_valid
  end

  it "only serves approved questions via .approved" do
    ok = create(:question)
    create(:question, status: "draft")
    create(:question, status: "rejected")
    expect(described_class.approved).to contain_exactly(ok)
  end

  it "filters by topic and difficulty; blank means all" do
    t = create(:topic)
    q1 = create(:question, difficulty: 1).tap { _1.topics << t }
    q2 = create(:question, difficulty: 3)
    expect(described_class.with_any_topic([t])).to contain_exactly(q1)
    expect(described_class.with_any_topic([])).to contain_exactly(q1, q2)
    expect(described_class.with_difficulty([3])).to contain_exactly(q2)
  end

  it "tracks stats" do
    q = create(:question)
    expect(q.percent_correct).to be_nil
    q.record_result!(correct: true, answer_ms: 2000)
    q.record_result!(correct: false, answer_ms: 4000)
    q.reload
    expect([q.times_served, q.times_correct, q.total_answer_ms]).to eq [2, 1, 6000]
    expect(q.percent_correct).to eq 50.0
  end
end

RSpec.describe Question, "flags" do
  def q(served, correct, difficulty = 2) = build(:question, times_served: served, times_correct: correct, difficulty: difficulty)

  it "stays quiet until enough players have seen the question" do
    expect(q(19, 0).flags).to eq []
  end
  it "flags questions almost nobody or everybody gets right" do
    expect(q(20, 4).flags).to include("too_hard")
    expect(q(20, 20).flags).to include("too_easy")
    expect(q(20, 12).flags).to eq []
  end
  it "flags difficulty labels that disagree with results" do
    expect(q(20, 19, 3).flags).to include("easier_than_labelled")
    expect(q(20, 8, 1).flags).to include("harder_than_labelled")
  end
  it "computes average answer time" do
    expect(build(:question, times_served: 4, total_answer_ms: 10_000).avg_answer_ms).to eq 2500
  end
end
