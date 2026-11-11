FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "Editor #{n}" }
    sequence(:email_address) { |n| "user#{n}@example.com" }
    password { "password" }
    role { :editor }

    trait :admin do
      sequence(:name) { |n| "Admin #{n}" }
      role { :admin }
    end
  end
end
