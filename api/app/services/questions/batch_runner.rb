module Questions
  # Creates a GenerationBatch, calls the Generator, and saves the results as DRAFT questions
  # (never approved: a human reviews each one). Skips near-duplicates of existing questions.
  class BatchRunner
    AVOID_LIMIT = 150

    def self.normalize_prompt(text) = text.to_s.downcase.gsub(/[^a-z0-9 ]/, "").squeeze(" ").strip

    def self.start!(city:, topic_slugs:, count:, difficulty: nil, background: true, generator_class: Generator)
      topics = topic_slugs.present? ? Topic.where(slug: topic_slugs).to_a : Topic.all.to_a
      raise ArgumentError, "No matching topics" if topics.empty?
      batch = GenerationBatch.create!(city: city, topic_slugs: topics.map(&:slug), requested_count: count.to_i.clamp(1, 40),
                                      difficulty: difficulty.presence&.to_s, model: Generator::MODEL, status: "running")
      runner = new(batch, topics, generator_class)
      if background
        Thread.new { Rails.application.executor.wrap { runner.run } }
      else
        runner.run
      end
      batch
    end

    def initialize(batch, topics, generator_class = Generator)
      @batch, @topics, @generator_class = batch, topics, generator_class
    end

    def run
      existing = Question.for_city(@batch.city).pluck(:prompt)
      known = existing.map { self.class.normalize_prompt(_1) }.to_set
      recent = Question.for_city(@batch.city).with_any_topic(@topics).order(id: :desc).limit(AVOID_LIMIT).pluck(:prompt)
      result = @generator_class.new(city: @batch.city, topics: @topics, count: @batch.requested_count,
                                    difficulty: @batch.difficulty, avoid_prompts: recent).call
      skipped = result.dropped.size
      created = 0
      result.questions.each do |attrs|
        key = self.class.normalize_prompt(attrs[:prompt])
        if known.include?(key)
          skipped += 1
          next
        end
        known << key
        q = Question.new(attrs.except(:topic_slugs).merge(city: @batch.city, batch: @batch, status: "draft", generated_by: "ai"))
        q.topics = Topic.where(slug: attrs[:topic_slugs])
        q.save ? created += 1 : skipped += 1
      end
      @batch.update!(status: "done", created_count: created, skipped_count: skipped,
                     notes: "#{result.searched_urls.size} pages retrieved")
    rescue StandardError => e
      Rails.logger.error("[Questions::BatchRunner ##{@batch.id}] #{e.class}: #{e.message}")
      @batch.update!(status: "failed", error: "#{e.class}: #{e.message}".truncate(500))
    end
  end
end
