namespace :questions do
  desc "Import drafts from a YAML file: bin/rails questions:import FILE=db/question_drafts/buffalo/history.yml [CITY=buffalo]"
  task import: :environment do
    file = ENV.fetch("FILE") { abort "Set FILE=path/to/drafts.yml" }
    city = City.find_by!(slug: ENV.fetch("CITY", "buffalo"))
    r = Questions::DraftImporter.new(city: city).import_file(file)
    puts "Batch ##{r.batch.id}: #{r.created} drafts created, #{r.skipped} skipped."
    r.problems.each { puts "  - #{_1}" }
    puts "Review them at /admin/review?batch=#{r.batch.id}"
  end

  desc "Export approved questions to db/seeds/approved_questions.json (loaded by db:seed on deploy)"
  task export_approved: :environment do
    rows = Question.approved.includes(:city, :topics).order(:id).map do |q|
      { city: q.city.slug, prompt: q.prompt, correct_answer: q.correct_answer, wrong_answers: q.wrong_answers,
        explanation: q.explanation, source_url: q.source_url, source_verified: q.source_verified,
        difficulty: q.difficulty, generated_by: q.generated_by, topics: q.topics.map(&:slug).sort }
    end
    path = Rails.root.join("db/seeds/approved_questions.json")
    File.write(path, JSON.pretty_generate(rows) + "\n")
    puts "Wrote #{rows.size} approved questions to #{path}"
  end
end
