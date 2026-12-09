FactoryBot.define do
  factory :topic do
    sequence(:slug) { |n| "topic-#{n}" }
    sequence(:name) { |n| "Topic #{n}" }
    icon { "pin" }
    category_group { "landmarks" }
  end
end
