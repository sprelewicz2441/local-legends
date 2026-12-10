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
