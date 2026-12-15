City.find_or_create_by!(slug: "buffalo") do |c|
  c.name = "Buffalo, NY"
  c.theme = { "primary" => "#2f6bff", "accent" => "#ff3b4e", "deep" => "#0a1230", "highlight" => "#ffc83d" }
end

[
  %w[bills Bills trophy sports], %w[sabres Sabres trophy sports], %w[bandits Bandits trophy sports],
  %w[college College\ sports trophy sports], %w[history History column history], %w[food Food fork food],
  %w[landmarks Landmarks pin landmarks], %w[culture Culture mask culture],
  %w[music Music mask culture], %w[baseball Baseball trophy sports]
].each do |slug, name, icon, group|
  Topic.find_or_create_by!(slug: slug) { |t| t.name = name; t.icon = icon; t.category_group = group }
end

# Placeholder questions: development only, never production.
if Rails.env.development?
  city = City.find_by!(slug: "buffalo")
  YAML.load_file(Rails.root.join("db/seeds/dev_questions.yml")).each do |difficulty, topic_slugs, prompt, correct, wrong|
    q = Question.find_or_initialize_by(city: city, prompt: prompt)
    next unless q.new_record?
    q.assign_attributes(difficulty: difficulty, correct_answer: correct, wrong_answers: wrong, status: "approved", generated_by: "seed")
    q.topics = Topic.where(slug: topic_slugs)
    q.save!
  end
end

# Approved question bank (exported with `bin/rails questions:export_approved`). Idempotent: only adds
# prompts that are not already present, so edits or rejections made later in the admin screen stick.
bank = Rails.root.join("db/seeds/approved_questions.json")
if bank.exist?
  cities = City.all.index_by(&:slug)
  topics = Topic.all.index_by(&:slug)
  existing = Question.pluck(:city_id, :prompt).to_set
  added = 0
  JSON.parse(bank.read).each do |row|
    city = cities[row["city"]] or next
    next if existing.include?([city.id, row["prompt"]])
    q = Question.new(row.slice("prompt", "correct_answer", "wrong_answers", "explanation", "source_url", "source_verified", "difficulty", "generated_by")
                        .merge(city: city, status: "approved", reviewed_at: Time.current))
    q.topics = row["topics"].filter_map { topics[_1] }
    q.save!
    added += 1
  end
  puts "Seeded #{added} approved questions"
end
