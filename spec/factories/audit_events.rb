FactoryBot.define do
  factory :audit_event do
    project
    auditable_type { "Article" }
    sequence(:auditable_id)
    sequence(:auditable_label) { |n| "Article #{n}" }
    action { :created }
    changeset { {} }
    actor_name { Actor.staff.name }
    actor_email { Actor.staff.email }
    source { :staff }

    trait :updated do
      action { :updated }
      changeset { { "title" => [ "Old title", "New title" ] } }
    end

    trait :deleted do
      action { :deleted }
    end

    # Made through the REST API (Actor.api), which has no email.
    trait :from_api do
      actor_name { Actor.api.name }
      actor_email { nil }
      source { :api }
    end
  end
end
