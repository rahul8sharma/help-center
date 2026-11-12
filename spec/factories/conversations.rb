FactoryBot.define do
  factory :conversation do
    project
    viewer { "visitor:#{SecureRandom.uuid}" }
  end
end
