FactoryBot.define do
  factory :article_page_rule do
    article
    path_pattern { "/v2/shop*" }
  end
end
