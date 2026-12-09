FactoryBot.define do
  factory :question do
    city
    sequence(:prompt) { |n| "Question #{n}?" }
    correct_answer { "Right" }
    wrong_answers { %w[Wrong1 Wrong2 Wrong3] }
    status { "approved" }
    difficulty { 2 }
  end
end
