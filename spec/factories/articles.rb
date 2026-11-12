FactoryBot.define do
  factory :article do
    project
    sequence(:title) { |n| "Article #{n}" }
    summary { "A short summary." }
    body { "<p>Some helpful words.</p>" }

    trait :published do
      status { :published }
      published_at { Time.current }
    end

    trait :archived do
      status { :archived }
    end

    # Shown only to visitors with one of its roles (a new role of the same project by default).
    trait :restricted do
      audience { :restricted }
      roles { [ association(:role, project: project) ] }
    end
  end
end
