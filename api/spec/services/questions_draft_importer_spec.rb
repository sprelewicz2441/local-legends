require "rails_helper"

RSpec.describe Questions::DraftImporter do
  let!(:city) { create(:city, slug: "buffalo") }
  let!(:history) { create(:topic, slug: "history", category_group: "history") }
  let(:importer) { described_class.new(city: city) }

  def entry(over = {})
    { "prompt" => "Which lake is Buffalo on?", "correct_answer" => "Lake Erie", "wrong_answers" => %w[Ontario Huron Superior],
      "explanation" => "e", "source_url" => "https://example.org/a", "difficulty" => 1, "topics" => ["history"], "verified" => true }.merge(over)
  end

  it "creates drafts (never approved) tagged claude_code, with the verified flag and topics" do
    r = importer.import([entry, entry("prompt" => "Two?", "verified" => false)])
    expect(r).to have_attributes(created: 2, skipped: 0)
    qs = r.batch.questions.order(:id)
    expect(qs.map(&:status).uniq).to eq ["draft"]
    expect(qs.map(&:generated_by).uniq).to eq ["claude_code"]
    expect(qs.map(&:source_verified)).to eq [true, false]
    expect(r.batch).to have_attributes(status: "done", model: "claude-code", topic_slugs: ["history"])
  end

  it "skips duplicates, unknown topics and invalid questions, reporting why" do
    create(:question, city: city, prompt: "Which lake is Buffalo on")
    r = importer.import([entry, entry("prompt" => "A?", "topics" => ["nope"]), entry("prompt" => "B?", "wrong_answers" => %w[x y]), entry("prompt" => "C?")])
    expect(r.created).to eq 1
    expect(r.problems.join("\n")).to include("duplicate", "no valid topic", "Wrong answers")
  end

  it "ignores non-http source links and never marks them verified" do
    q = importer.import([entry("source_url" => "javascript:x")]).batch.questions.first
    expect(q).to have_attributes(source_url: nil, source_verified: false)
  end

  it "reads a YAML file" do
    path = Rails.root.join("tmp/drafts_spec.yml")
    File.write(path, [entry].to_yaml)
    expect(importer.import_file(path).created).to eq 1
  ensure
    File.delete(path) if path && File.exist?(path)
  end
end
