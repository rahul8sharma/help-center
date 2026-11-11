FactoryBot.define do
  factory :article_feedback do
    article
    visitor_token { SecureRandom.uuid }
    reaction { :happy }
  end
end
