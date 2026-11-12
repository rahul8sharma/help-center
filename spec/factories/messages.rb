FactoryBot.define do
  factory :message do
    conversation
    role { :visitor }
    body { "How do I do this?" }

    trait :bot do
      role { :bot }
      body { Widget::SuggestArticles::FOUND }
    end

    trait :ai do
      role { :ai }
      body { "Your booth is **B12** in Hall 3." }
    end

    trait :pending do
      role { :ai }
      status { :pending }
      body { "" }
    end
  end
end
