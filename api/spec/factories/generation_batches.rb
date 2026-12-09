FactoryBot.define do
  factory :generation_batch do
    city
    topic_slugs { ["history"] }
    requested_count { 10 }
    model { "claude-opus-5-5" }
    status { "running" }
  end
end
