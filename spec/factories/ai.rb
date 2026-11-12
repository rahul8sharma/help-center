FactoryBot.define do
  factory :ai_agent do
    project
    enabled { true }
    sequence(:name) { |n| "Helper #{n}" }
    endpoint_url { "http://127.0.0.1:11434/v1" }
    model { "phi4-mini" }
  end

  factory :knowledge_source do
    project
    sequence(:name) { |n| "Docs #{n}" }
    sequence(:repository) { |n| "acme/docs-#{n}" }

    trait(:ready) do
      status { :ready }
      last_synced_at { Time.current }
    end
  end

  factory :knowledge_chunk do
    knowledge_source
    project { knowledge_source.project }
    path { "docs/booths.md" }
    heading { "Finding your booth" }
    content { "Your booth number is on the Booth page of the portal." }
    sequence(:position)
  end

  factory :data_connector do
    project
    sequence(:name) { |n| "Portal database #{n}" }
    kind { :postgres }
    connection_url { "postgres://reader:secret@localhost/portal" }

    trait :api do
      kind { :api }
      connection_url { "https://portal.example.com/api" }
      signing_secret { "a-signing-secret-of-32-characters" }
    end
  end

  factory :data_query do
    data_connector
    sequence(:name) { |n| "Lookup #{n}" }
    description { "The visitor's recent orders." }
    statement { "SELECT number, state FROM orders WHERE user_id = :user_id" }

    trait :api do
      data_connector { association :data_connector, :api }
      statement { "/orders?user_id={user_id}" }
    end
  end
end
