FactoryBot.define do
  factory :contact_request do
    project
    name { "Ada Lovelace" }
    email { "ada@example.com" }
    message { "I can't find my invoice." }
    page_url { "/v2/orders" }
  end
end
