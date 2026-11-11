FactoryBot.define do
  factory :project do
    sequence(:name) { |n| "Product #{n}" }
    brand_color { "#0f766e" }
    support_email { "support@example.com" }
    allowed_origins { [ "https://portal.example.com" ] }
    published { true }

    trait :unpublished do
      published { false }
    end
  end
end
