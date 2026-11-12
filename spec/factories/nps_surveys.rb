FactoryBot.define do
  factory :nps_survey do
    project
    sequence(:name) { |n| "Survey #{n}" }
    question { "How likely are you to recommend us to a friend or colleague?" }

    trait :active do
      active { true }
    end

    # Asked only of visitors with one of its roles (a new role of the same project by default).
    trait :restricted do
      audience { :restricted }
      roles { [ association(:role, project: project) ] }
    end

    # Shown up to max_views times per person.
    trait :limited do
      frequency { :limited }
      max_views { 3 }
    end

    # The default wording (NpsSurvey::DEFAULTS): labels, a follow-up per group and a thank-you message.
    trait :worded do
      low_label { NpsSurvey::DEFAULTS[:low_label] }
      high_label { NpsSurvey::DEFAULTS[:high_label] }
      detractor_follow_up { NpsSurvey::DEFAULTS[:detractor_follow_up] }
      passive_follow_up { NpsSurvey::DEFAULTS[:passive_follow_up] }
      promoter_follow_up { NpsSurvey::DEFAULTS[:promoter_follow_up] }
      thank_you_message { NpsSurvey::DEFAULTS[:thank_you_message] }
    end
  end

  factory :nps_survey_role do
    nps_survey
    role { association(:role, project: nps_survey.project) }
  end

  factory :nps_survey_view do
    nps_survey
    sequence(:viewer) { |n| "visitor:viewer-#{n}" }
    views_count { 1 }
    last_viewed_at { Time.current }
  end

  factory :nps_response do
    nps_survey
    sequence(:viewer) { |n| "visitor:viewer-#{n}" }
    score { 9 }

    trait :detractor do
      score { 3 }
    end

    trait :passive do
      score { 7 }
    end

    trait :with_comment do
      comment { "The floor plan is easy to use." }
    end

    # Answered by a verified user of the host site.
    trait :verified do
      sequence(:external_user_id) { |n| "user-#{n}" }
      user_name { "Asha Rao" }
      user_email { "asha@example.com" }
    end
  end
end
