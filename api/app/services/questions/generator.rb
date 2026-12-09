module Questions
  # Asks Claude (with live web search) for a batch of trivia questions about a city.
  # Returns plain attribute hashes; nothing is saved here (see Questions::BatchRunner).
  # Every question carries a source_url; `source_verified` is true only when that URL
  # appeared in the web search results Claude actually retrieved.
  class Generator
    MODEL = ENV.fetch("QUESTION_MODEL", "claude-opus-5-5")
    EFFORT = ENV.fetch("QUESTION_EFFORT", "medium")
    MAX_RESUMES = 6
    Result = Struct.new(:questions, :dropped, :searched_urls, keyword_init: true)

    class Error < StandardError; end

    def initialize(city:, topics:, count:, difficulty: nil, avoid_prompts: [], client: nil)
      @city = city
      @topics = topics
      @count = count
      @difficulty = difficulty
      @avoid = avoid_prompts
      @client = client
    end

    def call
      message, urls = run_conversation
      parsed = extract_json(message_text(message))
      questions, dropped = [], []
      Array(parsed["questions"]).each do |raw|
        attrs = normalize(raw, urls)
        attrs ? questions << attrs : dropped << raw
      end
      Result.new(questions: questions, dropped: dropped, searched_urls: urls.to_a)
    end

    def system_prompt
      <<~PROMPT
        You write multiple-choice trivia questions about #{@city.name} for a live party game
        played on phones. A human editor reviews every question before it goes live, so accuracy
        and a checkable source matter more than volume.

        Method: use web search to find authoritative pages (official sites, museums, city and
        county government, major newspapers, encyclopedias, team and league sites) and write each
        question from a fact a page actually states. Do not write a question from memory alone.

        Each question must have:
        - prompt: self-contained, one sentence, no "which of these" without a clear subject.
        - correct_answer: short (a few words), unambiguously correct and the only correct option.
        - wrong_answers: exactly 3 plausible, clearly wrong distractors of the same kind as the
          correct answer (same type, similar length). Never a joke answer, never "all of the above".
        - explanation: one sentence giving the fact, shown after the reveal.
        - source_url: the exact URL of a page you retrieved that states the fact. One URL, no
          search-engine links, no made-up URLs.
        - difficulty: 1 = most locals know it, 2 = a fan or long-time resident knows it, 3 = only
          an enthusiast knows it.
        - topics: one or more slugs from the allowed topic list.

        Avoid facts that go stale ("current", "latest", "this season") unless the question names the
        year. Avoid opinion or "best" questions. No trick questions. Do not use team logos,
        uniforms or official fonts in any way; plain text only. Questions in the same batch must
        cover different facts.

        When you are finished searching, reply with ONLY a JSON object, no prose, in this shape:
        {"questions":[{"prompt":"...","correct_answer":"...","wrong_answers":["...","...","..."],
        "explanation":"...","source_url":"https://...","difficulty":2,"topics":["history"]}]}
      PROMPT
    end

    def user_prompt
      lines = []
      lines << "Write #{@count} questions about #{@city.name}."
      lines << "Allowed topics (use these slugs): #{@topics.map { |t| "#{t.slug} (#{t.name})" }.join(', ')}."
      lines << "Spread the questions across these topics." if @topics.size > 1
      lines << (@difficulty ? "All questions should be difficulty #{@difficulty}." : "Mix difficulties 1, 2 and 3, mostly 1 and 2.")
      if @avoid.any?
        lines << "These questions already exist; do not repeat or closely paraphrase them:"
        lines.concat(@avoid.map { "- #{_1}" })
      end
      lines.join("\n")
    end

    private

    def client = (@client ||= Anthropic::Client.new)

    def run_conversation
      messages = [{ role: "user", content: user_prompt }]
      urls = Set.new
      message = nil
      (MAX_RESUMES + 1).times do
        message = client.messages.create(
          model: MODEL.to_sym, max_tokens: 16_000,
          thinking: { type: "adaptive" },
          output_config: { effort: EFFORT },
          system_: system_prompt,
          tools: [{ type: "web_search_20260318", name: "web_search" }],
          messages: messages
        )
        raise Error, "Claude declined this request (#{refusal_category(message)})" if message.stop_reason.to_s == "refusal"
        collect_urls(message, urls)
        break unless message.stop_reason.to_s == "pause_turn"
        # Server-side search loop hit its limit: send the response back unchanged to resume.
        messages << { role: "assistant", content: message.content.map { block_hash(_1) } }
      end
      raise Error, "Generation did not finish (stop reason: #{message.stop_reason})" if %w[pause_turn max_tokens].include?(message.stop_reason.to_s)
      [message, urls]
    end

    def refusal_category(message) = message.respond_to?(:stop_details) ? message.stop_details&.category : nil

    def block_hash(block) = block.respond_to?(:to_h) ? block.to_h : block

    def collect_urls(message, urls)
      message.content.each do |block|
        h = block_hash(block).deep_stringify_keys
        next unless h["type"].to_s.end_with?("_tool_result")
        results = h["content"]
        Array(results).each { |r| urls << UrlMatch.normalize(r["url"]) if r.is_a?(Hash) && r["url"] }
      end
    end

    def message_text(message)
      message.content.filter_map { |b| h = block_hash(b).deep_stringify_keys; h["text"] if h["type"].to_s == "text" }.join("\n")
    end

    def extract_json(text)
      fenced = text[/```(?:json)?\s*(\{.*\})\s*```/m, 1]
      candidate = fenced || text[/\{.*\}/m]
      raise Error, "Claude's reply did not contain JSON" unless candidate
      JSON.parse(candidate)
    rescue JSON::ParserError => e
      raise Error, "Could not parse Claude's JSON: #{e.message.truncate(120)}"
    end

    def normalize(raw, searched_urls)
      return nil unless raw.is_a?(Hash)
      wrong = Array(raw["wrong_answers"]).map { _1.to_s.strip }
      url = raw["source_url"].to_s.strip
      allowed = @topics.map(&:slug)
      topics = Array(raw["topics"]).map(&:to_s) & allowed
      topics = [allowed.first] if topics.empty? && allowed.size == 1
      attrs = {
        prompt: raw["prompt"].to_s.strip, correct_answer: raw["correct_answer"].to_s.strip, wrong_answers: wrong,
        explanation: raw["explanation"].to_s.strip.presence, source_url: url.presence,
        difficulty: raw["difficulty"].to_i.clamp(1, 3), topic_slugs: topics,
        source_verified: url.present? && searched_urls.include?(UrlMatch.normalize(url))
      }
      attrs[:source_url] = nil unless url.match?(%r{\Ahttps?://}i)
      attrs[:source_verified] = false if attrs[:source_url].nil?
      return nil if attrs[:prompt].blank? || attrs[:correct_answer].blank? || wrong.size != 3 || topics.empty?
      return nil unless (wrong + [attrs[:correct_answer]]).map(&:downcase).uniq.size == 4
      attrs
    end
  end
end
