require "rails_helper"

RSpec.describe NpsSurveySerializer do
  let(:project) { create(:project) }

  def results(**attributes)
    NpsSurveys::ResultsQuery::Result.new(responses: 0, detractors: 0, passives: 0, promoters: 0, people_shown: 0, by_score: {}, weekly: [],
                                         **attributes)
  end

  it "shows the survey with its role keys sorted, its follow-ups by group and the headline results it is given" do
    survey = create(:nps_survey, :active, :limited, :worded, project: project, name: "Q4 NPS", question: "Recommend us?",
                                                             audience: :restricted, starts_at: 1.day.ago, ends_at: 1.day.from_now,
                                                             roles: [ create(:role, project: project, key: "sm"),
                                                                      create(:role, project: project, key: "buyer") ])

    expect(described_class.call(survey, results: results(responses: 4, detractors: 1, passives: 1, promoters: 2, people_shown: 5))).to eq(
      id: survey.id, name: "Q4 NPS", question: "Recommend us?", low_label: "Not likely", high_label: "Very likely",
      follow_ups: { "detractor" => "We're sorry to hear that. What could we do better?", "passive" => "Thanks! What would make it a 10?",
                    "promoter" => "Great to hear! What do you like most?" },
      thank_you_message: "Thank you for your feedback!", audience: "restricted", roles: %w[buyer sm],
      frequency: "limited", max_views: 3, starts_at: survey.starts_at, ends_at: survey.ends_at, active: true, state: "live",
      results: { nps: 25, responses: 4, people_shown: 5, response_rate: 80, detractors: 1, passives: 1, promoters: 2 },
      created_at: survey.created_at, updated_at: survey.updated_at
    )
  end

  it "shows an inactive survey for everyone without answers, follow-ups or labels" do
    survey = create(:nps_survey, project: project)

    expect(described_class.call(survey, results: results)).to include(
      active: false, state: "inactive", audience: "everyone", roles: [], low_label: nil, thank_you_message: nil,
      follow_ups: { "detractor" => nil, "passive" => nil, "promoter" => nil },
      results: { nps: nil, responses: 0, people_shown: 0, response_rate: nil, detractors: 0, passives: 0, promoters: 0 }
    )
  end
end
