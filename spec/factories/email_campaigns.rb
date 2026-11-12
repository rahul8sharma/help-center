FactoryBot.define do
  factory :email_campaign do
    project
    sequence(:name) { |n| "Email #{n}" }
    subject { "What's new" }
    body { "<div>Hello, here is what's new.</div>" }

    # Sent only to contacts with one of its roles (a new role of the same project by default).
    trait :restricted do
      audience { :restricted }
      roles { [ association(:role, project: project) ] }
    end

    trait :scheduled do
      status { :scheduled }
      scheduled_at { 1.day.from_now }
    end

    trait :sending do
      status { :sending }
    end

    trait :sent do
      status { :sent }
      sent_at { Time.current }
    end
  end

  factory :email_campaign_role do
    email_campaign
    role { association(:role, project: email_campaign.project) }
  end

  factory :email_delivery do
    email_campaign
    contact { association(:contact, project: email_campaign.project) }
    email { contact&.email || "someone@example.com" }
    name { contact&.name }

    trait :sent do
      status { :sent }
      sent_at { Time.current }
    end

    trait :failed do
      status { :failed }
      error { "550 Mailbox not found" }
    end

    trait :opened do
      sent
      opened_at { Time.current }
      opens_count { 1 }
    end

    trait :clicked do
      opened
      clicked_at { Time.current }
      clicks_count { 1 }
    end

    trait :unsubscribed do
      sent
      unsubscribed_at { Time.current }
    end
  end
end
