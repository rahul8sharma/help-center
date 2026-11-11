FactoryBot.define do
  factory :collection do
    project
    sequence(:name) { |n| "Collection #{n}" }
    description { "Articles about this topic." }
    icon { "📦" }
  end
end
