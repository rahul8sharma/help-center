require "rails_helper"

RSpec.describe "API: NPS survey responses" do
  include_context "an API project"

  let(:survey) { create(:nps_survey, project: project) }

  def respond(score, **attributes) = create(:nps_response, nps_survey: survey, score: score, **attributes)

  def call_api(headers, params = {}, id: survey.id) = get(api_v1_nps_survey_responses_path(id), headers:, params:)

  it_behaves_like "an authenticated API endpoint"

  it "lists the survey's answers newest first", :aggregate_failures do
    older = respond(3, comment: "Too slow.", external_user_id: "42", user_name: "Asha Rao", user_email: "asha@example.com",
                       page_url: "/exhibitors/dashboard", created_at: 2.hours.ago)
    newer = respond(10, created_at: 1.hour.ago)
    create(:nps_response, score: 0)
    call_api(headers)

    expect(response).to have_http_status(:ok)
    expect(json["data"].pluck("id")).to eq([ newer.id, older.id ])
    expect(json["data"].last).to include("score" => 3, "group" => "detractor", "comment" => "Too slow.", "user_id" => "42",
                                         "name" => "Asha Rao", "email" => "asha@example.com", "page_url" => "/exhibitors/dashboard")
    expect(json["data"].first).to include("score" => 10, "group" => "promoter", "comment" => nil, "user_id" => nil)
    expect(json["meta"]).to include("total_count" => 2)
  end

  it "filters by group and to answers with a comment", :aggregate_failures do
    respond(2, comment: "Slow")
    respond(4)
    respond(8, comment: "Okay")
    respond(10, comment: "Great")

    call_api(headers, { group: "detractor" })
    expect(json["data"].pluck("score")).to contain_exactly(2, 4)

    call_api(headers, { comments: "1" })
    expect(json["data"].pluck("score")).to contain_exactly(2, 8, 10)

    call_api(headers, { group: "passive", comments: "1" })
    expect(json["data"].pluck("score")).to eq([ 8 ])
  end

  it "ignores an unknown group and a comments value other than 1" do
    respond(2)
    respond(10)
    call_api(headers, { group: "fan", comments: "true" })

    expect(json["data"].size).to eq(2)
  end

  it "pages" do
    3.times { respond(9) }
    call_api(headers, { per_page: 2, page: 2 })

    expect(json["data"].size).to eq(1)
  end

  it "is a 404 for an unknown survey or another project's", :aggregate_failures do
    [ 0, create(:nps_survey).id ].each do |id|
      call_api(headers, id: id)

      expect(response).to have_http_status(:not_found)
      expect(json_error).to eq("status" => 404, "message" => "Not found.")
    end
  end
end
