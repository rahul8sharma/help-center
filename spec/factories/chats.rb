FactoryBot.define do
  factory :teammate do
    sequence(:name) { |n| "Teammate #{n}" }
    sequence(:email) { |n| "teammate#{n}@example.com" }
  end

  factory :chat do
    project
    sequence(:visitor_token) { |n| "visitor-token-#{n}" }
    viewer { "visitor:#{visitor_token}" }
    name { "Jane Doe" }
    email { "jane@example.com" }
    first_message { "My badge won't download." }
    last_message_at { Time.current }

    trait :verified do
      identity_verified { true }
      sequence(:external_user_id) { |n| "user-#{n}" }
      viewer { "user:#{external_user_id}" }
    end

    trait :closed do
      status { :closed }
      closed_at { Time.current }
      closed_by { "teammate" }
    end
  end

  factory :chat_message do
    chat
    author { "visitor" }
    body { "My badge won't download." }

    trait(:by_teammate) do
      author { "teammate" }
      teammate
      body { "Let me look into that for you." }
    end

    trait(:note) do
      author { "note" }
      teammate
      body { "Badge service had an outage this morning." }
    end

    trait(:event) do
      author { "event" }
      body { "Teammate closed the chat" }
    end
  end

  factory :ticket do
    chat
    teammate
    work_item_type { "bug" }
    title { "Badge PDF fails to download" }
    description { "The customer gets an error when downloading their badge." }
    priority { 2 }
  end
end
