FactoryBot.define do
  factory :contact do
    project
    sequence(:external_id) { |n| "user-#{n}" }
    sequence(:name) { |n| "Contact #{n}" }
    sequence(:email) { |n| "contact#{n}@example.com" }
    last_seen_at { Time.current }

    trait :unsubscribed do
      unsubscribed_at { Time.current }
    end

    trait :without_email do
      email { nil }
    end
  end
end
