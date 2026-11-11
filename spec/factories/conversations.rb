FactoryBot.define do
  factory :conversation do
    project
    visitor_token { SecureRandom.uuid }
  end
end
