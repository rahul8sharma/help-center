require "rails_helper"

RSpec.describe "Project activity (audit log)" do
  let(:project) { create(:project, name: "OneView") }

  def items = css_select("ol > li")

  describe "GET /projects/:slug/audit_log" do
    it "says when nothing has changed yet", :aggregate_failures do
      create(:audit_event, auditable_label: "Elsewhere")
      get project_audit_log_path(project)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No changes yet")
      expect(response.body).not_to include("Elsewhere")
      assert_select "a", text: "Clear", count: 0
      assert_select "a[href=?]", project_audit_log_path(project, format: :csv), text: "Download CSV"
    end

    it "lists this project's changes newest first, with who made them and where", :aggregate_failures do
      create(:audit_event, project: project, auditable_label: "Badges", created_at: 2.hours.ago)
      create(:audit_event, :from_api, :updated, project: project, auditable_type: "Popup", auditable_label: "Hall B", created_at: 1.hour.ago)
      create(:audit_event, auditable_label: "Another project's article")
      get project_audit_log_path(project)

      expect(items.size).to eq(2)
      expect(items.first.text.squish).to include("REST API updated popup “Hall B”", "Updated", "Popup")
      expect(items.first.at_css("span[aria-hidden=true]").text).to eq("API")
      expect(items.last.text.squish).to include("Rahul Sharma (rahul.sharma@saksoft.com) created article “Badges”", "Created", "Article")
      expect(items.last.at_css("span[aria-hidden=true]").text).to eq("RS")
      expect(items.last.text).not_to include("REST API")
      expect(response.body).not_to include("Another project's article")
      assert_select "nav[aria-label=Pagination]", text: /Showing 1–2 of 2 changes/
    end

    it "shows a created record's values, an update's before and after, and nothing for a deletion", :aggregate_failures do
      create(:audit_event, :deleted, project: project, auditable_label: "Gone", created_at: 3.hours.ago)
      create(:audit_event, :updated, project: project, changeset: { "title" => %w[Old New], "active" => [ false, true ] }, created_at: 2.hours.ago)
      create(:audit_event, project: project, changeset: { "title" => [ nil, "Fresh" ], "summary" => [ nil, "Short" ] }, created_at: 1.hour.ago)
      get project_audit_log_path(project)

      created, updated, deleted = items
      expect(created.at_css("summary").text).to eq("2 changes")
      expect(created.css("dt").map(&:text)).to eq(%w[Title Summary])
      expect(created.css("dd").map { |dd| dd.text.squish }).to eq(%w[Fresh Short])
      expect(created.css("del")).to be_empty
      expect(updated.css("del").map(&:text)).to eq(%w[Old Off])
      expect(updated.css("ins").map(&:text)).to eq(%w[New On])
      expect(deleted.css("details")).to be_empty
    end

    it "summarises regenerated keys and switching the project off", :aggregate_failures do
      hidden = [ AuditEvent::REDACTED, AuditEvent::REDACTED ]
      create(:audit_event, project: project, auditable_type: "Project", auditable_label: "OneView", action: :updated,
                           changeset: { "api_key" => hidden }, created_at: 1.hour.ago)
      create(:audit_event, project: project, auditable_type: "Project", auditable_label: "OneView", action: :updated,
                           changeset: { "enabled" => [ true, false ] })
      get project_audit_log_path(project)

      expect(items.map { |item| item.at_css("p").text.squish }).to eq([
        "Rahul Sharma (rahul.sharma@saksoft.com) disabled the project “OneView”",
        "Rahul Sharma (rahul.sharma@saksoft.com) regenerated the API key “OneView”"
      ])
      expect(response.body).to include("Project settings", "[hidden]")
    end

    describe "filters" do
      before do
        create(:audit_event, project: project, auditable_label: "Created article")
        create(:audit_event, :updated, project: project, auditable_type: "Role", auditable_label: "Updated role")
        create(:audit_event, :deleted, :from_api, project: project, auditable_type: "Popup", auditable_label: "Deleted popup")
      end

      def labels = items.map { |item| item.at_css("span.font-medium").text.delete("“”") }

      it "by type, action and source", :aggregate_failures do
        get project_audit_log_path(project, type: "Role")
        expect(labels).to eq([ "Updated role" ])

        get project_audit_log_path(project, event: "created")
        expect(labels).to eq([ "Created article" ])

        get project_audit_log_path(project, source: "api")
        expect(labels).to eq([ "Deleted popup" ])

        get project_audit_log_path(project, type: "Popup", event: "deleted", source: "staff")
        expect(response.body).to include("No changes match these filters")
      end

      it "by NPS survey, a type of its own", :aggregate_failures do
        create(:audit_event, project: project, auditable_type: "NpsSurvey", auditable_label: "Q4 NPS")
        get project_audit_log_path(project, type: "NpsSurvey")

        expect(labels).to eq([ "Q4 NPS" ])
        assert_select "select[name=type] option[selected][value=NpsSurvey]", text: "NPS survey"
      end

      it "keeps the chosen filters in the form, the Clear link and the CSV link", :aggregate_failures do
        get project_audit_log_path(project, type: "Role", event: "updated", source: "staff")

        assert_select "select[name=type] option[selected][value=Role]"
        assert_select "select[name=event] option[selected][value=updated]"
        assert_select "select[name=source] option[selected][value=staff]"
        assert_select "a[href=?]", project_audit_log_path(project), text: "Clear"
        assert_select "a[href=?]", project_audit_log_path(project, format: :csv, type: "Role", event: "updated", source: "staff"),
                      text: "Download CSV"
      end

      it "ignores unknown values" do
        get project_audit_log_path(project, type: "Conversation", event: "viewed", source: "widget")

        expect(labels).to contain_exactly("Created article", "Updated role", "Deleted popup")
      end

      it "ignores blank values, as the form sends for All", :aggregate_failures do
        get project_audit_log_path(project, type: "", event: "", source: "")

        expect(items.size).to eq(3)
        assert_select "a", text: "Clear", count: 0
      end
    end

    describe "pagination" do
      before do
        create_list(:audit_event, 25, project: project, auditable_type: "Role", created_at: 1.day.ago)
        create(:audit_event, project: project, auditable_type: "Role", auditable_label: "Oldest", created_at: 2.days.ago)
      end

      it "shows 25 per page, with links that keep the filters", :aggregate_failures do
        get project_audit_log_path(project, type: "Role")

        expect(items.size).to eq(25)
        expect(response.body).not_to include("Oldest")
        assert_select "nav[aria-label=Pagination] a[rel=next][href=?]", project_audit_log_path(project, type: "Role", page: 2)

        get project_audit_log_path(project, type: "Role", page: 2)

        expect(items.size).to eq(1)
        expect(response.body).to include("Oldest")
        assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_audit_log_path(project, type: "Role")
      end
    end

    it "is a 404 for an unknown project" do
      get project_audit_log_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /projects/:slug/audit_log.csv" do
    def rows = CSV.parse(response.body)

    it "downloads every change, newest first, named after the project and the day", :aggregate_failures do
      travel_to Time.zone.local(2026, 11, 12, 10, 30) do
        create(:audit_event, project: project, auditable_label: "Badges", changeset: { "title" => [ nil, "Badges" ], "active" => [ nil, true ] },
                             created_at: 2.hours.ago)
        create(:audit_event, :from_api, :updated, project: project, auditable_type: "Popup", auditable_label: "Hall B",
                                                  changeset: { "title" => [ "Hall A", "Hall B" ], "footer_text" => [ "Bye", nil ] })
        create(:audit_event, auditable_label: "Another project's article")
        get project_audit_log_path(project, format: :csv)
      end

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/csv")
      expect(response.headers["Content-Disposition"]).to include('attachment; filename="oneview-activity-2026-11-12.csv"')
      expect(rows).to eq([
        [ "Time (UTC)", "Name", "Email", "Source", "Action", "Type", "Record", "Changes" ],
        [ "2026-11-12T10:30:00Z", "REST API", nil, "api", "Updated popup", "Popup", "Hall B",
          "Title: Hall A -> Hall B; Footer text: Bye -> (empty)" ],
        [ "2026-11-12T08:30:00Z", "Rahul Sharma", "rahul.sharma@saksoft.com", "staff", "Created article", "Article", "Badges",
          "Title: Badges; Active: On" ]
      ])
    end

    it "has only the header row without changes" do
      get project_audit_log_path(project, format: :csv)

      expect(rows).to eq([ Projects::AuditLogsController::CSV_COLUMNS ])
    end

    it "applies the filters" do
      create(:audit_event, project: project, auditable_type: "Role", auditable_label: "Exhibitor")
      create(:audit_event, project: project, auditable_type: "Article", auditable_label: "Badges")
      get project_audit_log_path(project, format: :csv, type: "Role")

      expect(rows.drop(1).map { |row| row[6] }).to eq([ "Exhibitor" ])
    end

    it "keeps cells that look like formulas as text" do
      create(:audit_event, :deleted, project: project, auditable_label: "=HYPERLINK(\"https://evil.example\")")
      create(:audit_event, :deleted, project: project, auditable_label: "+1")
      create(:audit_event, :deleted, project: project, auditable_label: "-1")
      create(:audit_event, :deleted, project: project, auditable_label: "@SUM(A1)")
      create(:audit_event, :deleted, project: project, auditable_label: "Plain = text")
      get project_audit_log_path(project, format: :csv)

      expect(rows.drop(1).map { |row| row[6] })
        .to eq([ "Plain = text", "'@SUM(A1)", "'-1", "'+1", "'=HYPERLINK(\"https://evil.example\")" ])
    end
  end
end
