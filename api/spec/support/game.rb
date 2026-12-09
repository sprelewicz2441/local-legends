RSpec.configure do |c|
  c.before { Game::Store.redis.flushdb }
end

# Builds a city with approved questions so games can run.
def seed_game_questions(count: 12, difficulty: 2)
  city = City.find_by(slug: "buffalo") || create(:city, slug: "buffalo")
  topic = Topic.find_by(slug: "food") || create(:topic, slug: "food", category_group: "food")
  count.times { |i| create(:question, city: city, prompt: "Q#{i}?", correct_answer: "Right#{i}", wrong_answers: %W[W#{i}a W#{i}b W#{i}c], difficulty: difficulty).topics << topic }
  city
end
