FactoryBot.define do
  factory :message do
    conversation
    role { :visitor }
    body { "How do I do this?" }

    trait :bot do
      role { :bot }
      body { Widget::AnswerQuestion::FOUND }
    end
  end
end
