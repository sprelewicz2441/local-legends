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
end
