FactoryBot.define do
  factory :article do
    project
    association :author, factory: :user
    sequence(:title) { |n| "Article #{n}" }
    summary { "A short summary." }
    body { "<p>Some helpful words.</p>" }

    trait :published do
      status { :published }
      published_at { Time.current }
    end

    trait :archived do
      status { :archived }
    end
  end
end
