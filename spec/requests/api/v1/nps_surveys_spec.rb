require "rails_helper"

RSpec.describe "API: NPS surveys" do
  include_context "an API project"

  let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
  let(:buyer) { create(:role, project: project, key: "buyer") }

  def answers(survey, *scores) = scores.each { |score| create(:nps_response, nps_survey: survey, score: score) }

  describe "GET /api/v1/nps_surveys" do
    def call_api(headers, params = {}) = get(api_v1_nps_surveys_path, headers:, params:)

    it_behaves_like "an authenticated API endpoint"

    it "lists the project's surveys newest first, each with its results", :aggregate_failures do
      older = create(:nps_survey, project: project, name: "Older", created_at: 2.days.ago)
      newer = create(:nps_survey, :active, :worded, project: project, name: "Newer", audience: :restricted, roles: [ buyer, exhibitor ])
      answers(newer, 10, 9, 7, 3)
      create_list(:nps_survey_view, 5, nps_survey: newer)
      create(:nps_survey, project: create(:project), name: "Elsewhere")
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"].pluck("id")).to eq([ newer.id, older.id ])
      expect(json["data"].first).to include(
        "name" => "Newer", "state" => "live", "roles" => %w[buyer exhibitor], "frequency" => "once",
        "follow_ups" => { "detractor" => NpsSurvey::DEFAULTS[:detractor_follow_up], "passive" => NpsSurvey::DEFAULTS[:passive_follow_up],
                          "promoter" => NpsSurvey::DEFAULTS[:promoter_follow_up] },
        "results" => { "nps" => 25, "responses" => 4, "people_shown" => 5, "response_rate" => 80, "detractors" => 1, "passives" => 1,
                       "promoters" => 2 }
      )
      expect(json["data"].last).to include(
        "state" => "inactive",
        "results" => { "nps" => nil, "responses" => 0, "people_shown" => 0, "response_rate" => nil, "detractors" => 0, "passives" => 0,
                       "promoters" => 0 }
      )
      expect(json["meta"]).to eq("page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 2)
    end

    it "pages, still giving each survey its own results", :aggregate_failures do
      surveys = create_list(:nps_survey, 3, project: project)
      answers(surveys.first, 10)
      call_api(headers, per_page: 2, page: 2)

      expect(json["data"].sole).to include("id" => surveys.first.id, "results" => include("responses" => 1, "nps" => 100))
    end

    it "works out the results of every survey in two queries, not two per survey" do
      create_list(:nps_survey, 3, project: project)
      allow(NpsSurveys::ResultsQuery).to receive(:summaries).and_call_original
      call_api(headers)

      expect(NpsSurveys::ResultsQuery).to have_received(:summaries).once
    end

    it "is an empty page without surveys" do
      call_api(headers)

      expect(json).to eq("data" => [], "meta" => { "page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 0 })
    end
  end

  describe "GET /api/v1/nps_surveys/:id" do
    let(:survey) { create(:nps_survey, :active, project: project, name: "Q4 NPS", question: "Recommend us?") }

    def call_api(headers, id = survey.id) = get(api_v1_nps_survey_path(id), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "shows the survey with its results", :aggregate_failures do
      answers(survey, 9, 9, 0)
      create_list(:nps_survey_view, 4, nps_survey: survey)
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"]).to include(
        "id" => survey.id, "name" => "Q4 NPS", "question" => "Recommend us?", "active" => true, "audience" => "everyone", "roles" => [],
        "results" => { "nps" => 33, "responses" => 3, "people_shown" => 4, "response_rate" => 75, "detractors" => 1, "passives" => 0,
                       "promoters" => 2 }
      )
    end

    it "is a 404 for an unknown survey or another project's", :aggregate_failures do
      [ 0, create(:nps_survey).id ].each do |id|
        call_api(headers, id)

        expect(response).to have_http_status(:not_found)
        expect(json_error).to eq("status" => 404, "message" => "Not found.")
      end
    end
  end

  it "writes nothing to the activity log" do
    survey = create(:nps_survey, project: project)
    get api_v1_nps_surveys_path, headers: headers
    get api_v1_nps_survey_path(survey), headers: headers
    get api_v1_nps_survey_responses_path(survey), headers: headers

    expect(AuditEvent.where(auditable_type: "NpsSurvey")).to be_empty
  end
end
