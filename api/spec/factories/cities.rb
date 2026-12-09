FactoryBot.define do
  factory :city do
    sequence(:name) { |n| "City #{n}" }
    sequence(:slug) { |n| "city-#{n}" }
    theme { { "primary" => "#2f6bff", "accent" => "#ff3b4e", "deep" => "#0a1230", "highlight" => "#ffc83d" } }
  end
end
