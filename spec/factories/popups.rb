FactoryBot.define do
  factory :popup do
    project
    sequence(:title) { |n| "Popup #{n}" }
    body { "<p>Something new to tell you.</p>" }

    trait :active do
      active { true }
    end

    # Shown only to visitors with one of its roles (a new role of the same project by default).
    trait :restricted do
      audience { :restricted }
      roles { [ association(:role, project: project) ] }
    end

    # Shown up to max_views times per person.
    trait :limited do
      frequency { :limited }
      max_views { 3 }
    end
  end

  factory :popup_role do
    popup
    role { association(:role, project: popup.project) }
  end

  factory :popup_view do
    popup
    sequence(:viewer) { |n| "visitor:viewer-#{n}" }
    views_count { 1 }
    last_viewed_at { Time.current }
  end
end
