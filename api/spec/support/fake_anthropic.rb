# Stands in for Anthropic::Client in specs: returns queued messages, records requests.
class FakeAnthropic
  Message = Struct.new(:content, :stop_reason, :stop_details, keyword_init: true)
  attr_reader :requests

  def initialize(*messages) = (@queue = messages; @requests = [])
  def messages = self
  def create(**kw)
    @requests << kw
    @queue.shift or raise "FakeAnthropic: no more queued messages"
  end

  def self.text(json_or_text, stop: :end_turn, search_urls: [])
    text = json_or_text.is_a?(String) ? json_or_text : JSON.generate(json_or_text)
    blocks = []
    blocks << { type: "server_tool_use", name: "web_search", input: { query: "x" } }
    blocks << { type: "web_search_tool_result", content: search_urls.map { { type: "web_search_result", url: _1, title: "t" } } }
    blocks << { type: "text", text: text }
    Message.new(content: blocks, stop_reason: stop)
  end

  def self.question(over = {})
    { prompt: "Which lake borders Buffalo?", correct_answer: "Lake Erie", wrong_answers: ["Lake Ontario", "Lake Huron", "Lake Superior"],
      explanation: "Buffalo is on Lake Erie.", source_url: "https://en.wikipedia.org/wiki/Buffalo,_New_York", difficulty: 1, topics: ["history"] }.merge(over)
  end
end
