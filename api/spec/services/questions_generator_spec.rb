require "rails_helper"

RSpec.describe Questions::Generator do
  let(:city) { create(:city, slug: "buffalo", name: "Buffalo, NY") }
  let(:history) { create(:topic, slug: "history", name: "History", category_group: "history") }
  let(:food) { create(:topic, slug: "food", name: "Food", category_group: "food") }
  let(:wiki) { "https://en.wikipedia.org/wiki/Buffalo,_New_York" }

  def run(client, topics: [history, food], **o) = described_class.new(city: city, topics: topics, count: 3, client: client, **o).call

  it "returns questions, marking sources as verified only when Claude actually retrieved that page" do
    reply = { questions: [
      FakeAnthropic.question,
      FakeAnthropic.question(prompt: "Q2?", correct_answer: "A2", wrong_answers: %w[b c d], source_url: "https://invented.example/page", topics: ["food"])
    ] }
    result = run(FakeAnthropic.new(FakeAnthropic.text(reply, search_urls: [wiki])))
    expect(result.questions.map { _1[:source_verified] }).to eq [true, false]
    expect(result.questions.first).to include(prompt: "Which lake borders Buffalo?", difficulty: 1, topic_slugs: ["history"])
  end

  it "matches verified URLs loosely (www, trailing slash, scheme, fragment)" do
    q = FakeAnthropic.question(source_url: "http://www.example.com/a/b/#top")
    result = run(FakeAnthropic.new(FakeAnthropic.text({ questions: [q] }, search_urls: ["https://example.com/a/b"])))
    expect(result.questions.first[:source_verified]).to be true
  end

  it "reads JSON out of a fenced code block with surrounding prose" do
    text = "Here you go:\n```json\n#{JSON.generate(questions: [FakeAnthropic.question])}\n```\nDone."
    expect(run(FakeAnthropic.new(FakeAnthropic.text(text))).questions.size).to eq 1
  end

  it "drops malformed questions instead of failing the batch" do
    bad = [
      FakeAnthropic.question(wrong_answers: %w[a b]),                         # only 2 wrong answers
      FakeAnthropic.question(wrong_answers: ["Lake Erie", "x", "y"]),         # duplicates the correct answer
      FakeAnthropic.question(topics: ["sports"]),                              # topic not requested
      FakeAnthropic.question(prompt: ""),
      FakeAnthropic.question(prompt: "Good one?", correct_answer: "Yes", wrong_answers: %w[No Maybe Never])
    ]
    result = run(FakeAnthropic.new(FakeAnthropic.text({ questions: bad })))
    expect(result.questions.map { _1[:prompt] }).to eq ["Good one?"]
    expect(result.dropped.size).to eq 4
  end

  it "drops non-http source URLs rather than storing them" do
    result = run(FakeAnthropic.new(FakeAnthropic.text({ questions: [FakeAnthropic.question(source_url: "javascript:alert(1)")] })))
    expect(result.questions.first).to include(source_url: nil, source_verified: false)
  end

  it "resumes a paused server-side search loop" do
    paused = FakeAnthropic::Message.new(content: [{ type: "server_tool_use", name: "web_search", input: {} }], stop_reason: :pause_turn)
    final = FakeAnthropic.text({ questions: [FakeAnthropic.question] })
    client = FakeAnthropic.new(paused, final)
    expect(run(client).questions.size).to eq 1
    expect(client.requests.size).to eq 2
    expect(client.requests.last[:messages].last[:role]).to eq "assistant"
  end

  it "raises clear errors for refusals, unparseable replies and truncation" do
    expect { run(FakeAnthropic.new(FakeAnthropic::Message.new(content: [], stop_reason: :refusal))) }.to raise_error(described_class::Error, /declined/)
    expect { run(FakeAnthropic.new(FakeAnthropic.text("sorry, no json here"))) }.to raise_error(described_class::Error, /JSON/)
    expect { run(FakeAnthropic.new(FakeAnthropic.text("{}", stop: :max_tokens))) }.to raise_error(described_class::Error, /did not finish/)
  end

  it "sends the search tool, the city, allowed topics and existing questions to avoid" do
    client = FakeAnthropic.new(FakeAnthropic.text({ questions: [] }))
    run(client, avoid_prompts: ["Already asked?"], difficulty: 3)
    req = client.requests.first
    expect(req[:tools]).to eq [{ type: "web_search_20260318", name: "web_search" }]
    expect(req[:system_]).to include("Buffalo, NY")
    user = req[:messages].first[:content]
    expect(user).to include("history (History)", "food (Food)", "Already asked?", "difficulty 3")
  end
end
