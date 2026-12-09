require "rails_helper"

RSpec.describe Questions::BatchRunner do
  let!(:city) { create(:city, slug: "buffalo") }
  let!(:history) { create(:topic, slug: "history", category_group: "history") }

  # Generator double that yields fixed attrs.
  def generator_returning(*questions, dropped: [])
    Class.new do
      define_singleton_method(:new) { |**_| Struct.new(:call).new(Questions::Generator::Result.new(questions: questions, dropped: dropped, searched_urls: %w[a b])) }
    end
  end

  def attrs(prompt, **o)
    { prompt: prompt, correct_answer: "R", wrong_answers: %w[a b c], explanation: "e", source_url: "https://x.test/1", difficulty: 2,
      topic_slugs: ["history"], source_verified: true }.merge(o)
  end

  it "saves draft AI questions linked to the batch, topics and source flag" do
    batch = described_class.start!(city: city, topic_slugs: ["history"], count: 5, background: false, generator_class: generator_returning(attrs("One?"), attrs("Two?", source_verified: false)))
    expect(batch.reload).to have_attributes(status: "done", created_count: 2, skipped_count: 0)
    qs = batch.questions.order(:id)
    expect(qs.map(&:status).uniq).to eq ["draft"]
    expect(qs.map(&:generated_by).uniq).to eq ["ai"]
    expect(qs.map(&:source_verified)).to eq [true, false]
    expect(qs.first.topics.map(&:slug)).to eq ["history"]
    expect(Question.approved).to be_empty
  end

  it "skips near-duplicates of existing questions and of earlier ones in the same batch" do
    create(:question, city: city, prompt: "Which lake borders Buffalo?")
    gen = generator_returning(attrs("which lake borders buffalo"), attrs("New?"), attrs("New!"), dropped: [{}])
    batch = described_class.start!(city: city, topic_slugs: [], count: 5, background: false, generator_class: gen)
    expect(batch.reload).to have_attributes(created_count: 1, skipped_count: 3)
  end

  it "records failures on the batch instead of raising" do
    gen = Class.new { def self.new(**) = Struct.new(:call).new.tap { |s| def s.call = raise(Questions::Generator::Error, "boom") } }
    batch = described_class.start!(city: city, topic_slugs: ["history"], count: 5, background: false, generator_class: gen)
    expect(batch.reload).to have_attributes(status: "failed")
    expect(batch.error).to include("boom")
  end

  it "needs at least one real topic" do
    Topic.delete_all
    expect { described_class.start!(city: city, topic_slugs: [], count: 5, background: false) }.to raise_error(ArgumentError)
  end
end
