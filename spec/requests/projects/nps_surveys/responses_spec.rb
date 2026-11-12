require "rails_helper"
require "csv"

RSpec.describe "NPS survey responses" do
  let(:project) { create(:project, name: "OneView") }
  let(:survey) { create(:nps_survey, :active, project: project, name: "Q4 NPS") }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0) }

  def respond(score, ago: 1.hour, **attributes) = create(:nps_response, nps_survey: survey, score: score, created_at: now - ago, **attributes)

  around { |example| travel_to(now) { example.run } }

  describe "GET index (HTML)" do
    it "heads the page with the survey's tabs, Responses current", :aggregate_failures do
      get project_nps_survey_responses_path(project, survey)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Responses · Q4 NPS · OneView/
      assert_select "nav[aria-label='Survey results'] a[aria-current=page][href=?]", project_nps_survey_responses_path(project, survey),
                    text: "Responses"
      assert_select "nav[aria-label='Survey results'] a[href=?]:not([aria-current])", project_nps_survey_path(project, survey), text: "Overview"
      assert_select "nav[aria-label=Project] a[aria-current=page]", text: "NPS surveys"
    end

    it "says when there are none", :aggregate_failures do
      get project_nps_survey_responses_path(project, survey)

      assert_select "p", text: "No responses yet"
      assert_select "ol", count: 0
      assert_select "a", text: "Clear", count: 0
      assert_select "a[href=?]", project_nps_survey_responses_path(project, survey, format: :csv), text: "Download CSV"
    end

    it "lists every answer newest first, with who gave it, where and their comment", :aggregate_failures do
      respond(3, ago: 2.hours, comment: "Too slow.", user_name: "Asha Rao", user_email: "asha@example.com", external_user_id: "42",
                 page_url: "/exhibitors/dashboard")
      respond(9, ago: 1.hour, user_email: "ben@example.com")
      respond(7, ago: 3.days)
      create(:nps_response, score: 0, comment: "Another survey's")

      get project_nps_survey_responses_path(project, survey)

      assert_select "ol li", count: 3
      items = css_select("ol li")
      expect(items.map { |item| item.at_css("span.size-10").text }).to eq(%w[9 3 7])
      expect(items[0].text.squish).to include("ben@example.com", "Promoter · about 1 hour ago", "No comment")
      expect(items[0].at_css(".chip")).to be_nil
      expect(items[1].text.squish).to include("Asha Rao asha@example.com Verified Detractor · about 2 hours ago · on /exhibitors/dashboard",
                                              "Too slow.")
      expect(items[1].at_css("span.size-10")["class"]).to include("bg-nps-detractor")
      expect(items[1].at_css("time")["datetime"]).to eq((now - 2.hours).iso8601)
      expect(items[2].text.squish).to include("Anonymous visitor", "Passive · 3 days ago")
      expect(response.body).not_to include("Another survey&#39;s")
    end

    it "filters by group and to answers with a comment, keeping the filters in the download link", :aggregate_failures do
      respond(2, comment: "Slow")
      respond(4)
      respond(10, comment: "Love it")

      get project_nps_survey_responses_path(project, survey, group: "detractor")
      expect(css_select("ol li span.size-10").map(&:text)).to contain_exactly("2", "4")
      assert_select "select[name=group] option[selected][value=detractor]"
      assert_select "a[href=?]", project_nps_survey_responses_path(project, survey), text: "Clear"

      get project_nps_survey_responses_path(project, survey, comments: "1")
      expect(css_select("ol li span.size-10").map(&:text)).to contain_exactly("2", "10")
      assert_select "input[type=checkbox][name=comments][checked]"

      get project_nps_survey_responses_path(project, survey, group: "detractor", comments: "1")
      expect(css_select("ol li span.size-10").map(&:text)).to eq([ "2" ])
      assert_select "a[href=?]", project_nps_survey_responses_path(project, survey, format: :csv, group: "detractor", comments: "1"),
                    text: "Download CSV"
    end

    it "ignores an unknown group and a comments value other than 1", :aggregate_failures do
      respond(2)
      respond(10)

      get project_nps_survey_responses_path(project, survey, group: "fan", comments: "yes")

      assert_select "ol li", count: 2
      assert_select "input[type=checkbox][name=comments][checked]", count: 0
    end

    it "says when no answer matches the filters" do
      respond(10)
      get project_nps_survey_responses_path(project, survey, group: "detractor")

      assert_select "p", text: "No responses match these filters"
    end

    it "shows 20 per page, keeping the filters in the page links", :aggregate_failures do
      21.times { |index| respond(9, ago: (index + 1).minutes) }
      respond(0)

      get project_nps_survey_responses_path(project, survey, group: "promoter")
      assert_select "ol li", count: 20
      assert_select "nav[aria-label=Pagination]", text: /Showing 1–20 of 21 responses/
      assert_select "nav[aria-label=Pagination] a[rel=next][href=?]", project_nps_survey_responses_path(project, survey, group: "promoter", page: 2)

      get project_nps_survey_responses_path(project, survey, group: "promoter", page: 2)
      assert_select "ol li", count: 1
      assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_nps_survey_responses_path(project, survey, group: "promoter")
    end

    it "is a 404 for another project's survey" do
      get project_nps_survey_responses_path(project, create(:nps_survey))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET index (CSV)" do
    def csv = CSV.parse(response.body)

    it "downloads every answer, newest first, as a dated file", :aggregate_failures do
      respond(3, ago: 2.hours, comment: "Too slow.", user_name: "Asha Rao", user_email: "asha@example.com", external_user_id: "42",
                 page_url: "/exhibitors/dashboard")
      respond(9, ago: 1.hour)

      get project_nps_survey_responses_path(project, survey, format: :csv)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/csv")
      expect(response.headers["Content-Disposition"]).to include('filename="q4-nps-responses-2026-11-12.csv"')
      expect(csv).to eq([
        [ "Time (UTC)", "Score", "Group", "Comment", "Name", "Email", "User ID", "Page" ],
        [ "2026-11-12T11:00:00Z", "9", "promoter", nil, nil, nil, nil, nil ],
        [ "2026-11-12T10:00:00Z", "3", "detractor", "Too slow.", "Asha Rao", "asha@example.com", "42", "/exhibitors/dashboard" ]
      ])
    end

    it "downloads only the filtered answers" do
      respond(3, comment: "Slow")
      respond(5)
      respond(10, comment: "Great")

      get project_nps_survey_responses_path(project, survey, format: :csv, group: "detractor", comments: "1")

      expect(csv.drop(1).map { |row| row[1] }).to eq([ "3" ])
    end

    it "keeps visitors' words as text where a spreadsheet would run them as a formula", :aggregate_failures do
      respond(1, comment: "=HYPERLINK(\"https://evil.example\")", user_name: "+Asha", user_email: "@asha", page_url: "-1+2")
      respond(2, comment: "Fine = good", user_name: "Ben")

      get project_nps_survey_responses_path(project, survey, format: :csv)

      expect(csv[1].drop(3)).to eq([ "Fine = good", "Ben", nil, nil, nil ])
      expect(csv[2].drop(3)).to eq([ "'=HYPERLINK(\"https://evil.example\")", "'+Asha", "'@asha", nil, "'-1+2" ])
    end

    it "is just the header without answers" do
      get project_nps_survey_responses_path(project, survey, format: :csv)

      expect(csv).to eq([ [ "Time (UTC)", "Score", "Group", "Comment", "Name", "Email", "User ID", "Page" ] ])
    end
  end
end
