module Questions
  # Loads question drafts written outside the app (e.g. by Claude Code in a terminal session)
  # from a YAML file. Everything lands as a DRAFT for review; nothing is auto-approved.
  #
  # File format: a YAML list of
  #   { prompt:, correct_answer:, wrong_answers: [3], explanation:, source_url:, difficulty: 1-3,
  #     topics: [slugs], verified: true|false }
  # `verified: true` means the author actually retrieved that page while writing the question.
  class DraftImporter
    Result = Struct.new(:batch, :created, :skipped, :problems, keyword_init: true)
    GENERATED_BY = "claude_code"

    def initialize(city:, label: "claude-code")
      @city = city
      @label = label
    end

    def import_file(path) = import(YAML.safe_load_file(path, permitted_classes: [Symbol]) || [], notes: File.basename(path))

    def import(entries, notes: nil)
      known = Question.for_city(@city).pluck(:prompt).map { BatchRunner.normalize_prompt(_1) }.to_set
      batch = GenerationBatch.create!(city: @city, topic_slugs: [], requested_count: [[entries.size, 1].max, 40].min, model: @label, status: "running", notes: notes)
      created = 0
      problems = []
      slugs = Set.new
      entries.each_with_index do |raw, i|
        e = raw.to_h.deep_stringify_keys
        key = BatchRunner.normalize_prompt(e["prompt"])
        if known.include?(key)
          problems << "##{i + 1} duplicate: #{e['prompt'].to_s.truncate(60)}"
          next
        end
        topics = Topic.where(slug: Array(e["topics"]))
        url = e["source_url"].to_s.strip
        q = Question.new(city: @city, batch: batch, status: "draft", generated_by: GENERATED_BY, prompt: e["prompt"].to_s.strip,
                         correct_answer: e["correct_answer"].to_s.strip, wrong_answers: Array(e["wrong_answers"]).map { _1.to_s.strip },
                         explanation: e["explanation"].presence, difficulty: e["difficulty"] || 2,
                         source_url: url.match?(%r{\Ahttps?://}i) ? url : nil, source_verified: e["verified"] == true && url.match?(%r{\Ahttps?://}i))
        q.topics = topics
        if topics.empty?
          problems << "##{i + 1} no valid topic: #{e['prompt'].to_s.truncate(60)}"
        elsif q.save
          known << key
          slugs.merge(topics.map(&:slug))
          created += 1
        else
          problems << "##{i + 1} #{q.errors.full_messages.to_sentence}: #{e['prompt'].to_s.truncate(60)}"
        end
      end
      batch.update!(status: "done", created_count: created, skipped_count: problems.size, topic_slugs: slugs.to_a.sort)
      Result.new(batch: batch, created: created, skipped: problems.size, problems: problems)
    end
  end
end
