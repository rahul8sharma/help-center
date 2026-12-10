require "rails_helper"

RSpec.describe "API: popups" do
  include_context "an API project"

  let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
  let(:buyer) { create(:role, project: project, key: "buyer") }

  describe "GET /api/v1/popups" do
    def call_api(headers, params = {}) = get(api_v1_popups_path, headers:, params:)

    it_behaves_like "an authenticated API endpoint"

    it "lists the project's popups newest first, with how many people saw each and how often", :aggregate_failures do
      older = create(:popup, project: project, title: "Older", created_at: 2.days.ago)
      newer = create(:popup, :active, :restricted, project: project, title: "Newer", roles: [ buyer, exhibitor ])
      create(:popup_view, popup: newer, views_count: 3)
      create(:popup_view, popup: newer, views_count: 2)
      create(:popup, title: "Elsewhere")
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"].pluck("id")).to eq([ newer.id, older.id ])
      expect(json["data"].first).to include("title" => "Newer", "state" => "live", "roles" => %w[buyer exhibitor],
                                            "views" => { "people" => 2, "views" => 5 })
      expect(json["data"].last).to include("state" => "inactive", "views" => { "people" => 0, "views" => 0 })
      expect(json["meta"]).to eq("page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 2)
    end

    it "pages" do
      create_list(:popup, 3, project: project)
      call_api(headers, per_page: 2, page: 2)

      expect(json["data"].size).to eq(1)
    end
  end

  describe "GET /api/v1/popups/:id" do
    let(:popup) { create(:popup, :active, project: project, title: "Hall B", body: "<p>Now <em>open</em>.</p>") }

    def call_api(headers, id = popup.id) = get(api_v1_popup_path(id), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "shows the popup with its views", :aggregate_failures do
      create(:popup_view, popup: popup, views_count: 4)
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"]).to include("id" => popup.id, "title" => "Hall B", "body_html" => "<p>Now <em>open</em>.</p>",
                                      "active" => true, "frequency" => "once", "views" => { "people" => 1, "views" => 4 })
    end

    it "is a 404 for an unknown popup or another project's", :aggregate_failures do
      [ 0, create(:popup).id ].each do |id|
        call_api(headers, id)

        expect(response).to have_http_status(:not_found)
        expect(json_error).to eq("status" => 404, "message" => "Not found.")
      end
    end
  end

  describe "POST /api/v1/popups" do
    let(:fields) do
      { title: "Show closes at 5pm", body: "<p>Pack up by 7pm.</p>", footer_text: "Thanks", link_url: "https://example.com/hours",
        link_label: "Hours", frequency: "limited", max_views: 4, starts_at: "2026-12-01T09:00:00Z", ends_at: "2026-12-02T17:00:00Z",
        active: true }
    end

    def call_api(headers, params = { popup: fields }) = post(api_v1_popups_path, headers:, params:, as: :json)

    it_behaves_like "an authenticated API endpoint"

    it "creates the popup", :aggregate_failures do
      travel_to Time.utc(2026, 11, 1) # before its dates, so it's scheduled
      expect { call_api(headers) }.to change(project.popups, :count).by(1)

      popup = project.popups.last
      expect(response).to have_http_status(:created)
      expect(popup).to have_attributes(title: "Show closes at 5pm", footer_text: "Thanks", frequency: "limited", max_views: 4,
                                       active: true, starts_at: Time.utc(2026, 12, 1, 9), ends_at: Time.utc(2026, 12, 2, 17))
      expect(json["data"]).to include("id" => popup.id, "state" => "scheduled", "body_html" => "<p>Pack up by 7pm.</p>",
                                      "link_label" => "Hours", "views" => { "people" => 0, "views" => 0 })
    end

    it "shares it with roles named by key", :aggregate_failures do
      exhibitor && buyer
      call_api(headers, popup: { title: "Exhibitors", audience: "restricted", roles: [ "Exhibitor", "buyer" ] })

      expect(response).to have_http_status(:created)
      expect(project.popups.last.roles).to contain_exactly(exhibitor, buyer)
      expect(json["data"]["roles"]).to eq(%w[buyer exhibitor])
    end

    it "is a 422 for role keys the project doesn't have", :aggregate_failures do
      exhibitor
      create(:role, key: "elsewhere")

      expect { call_api(headers, popup: { title: "Mixed", audience: "restricted", roles: %w[exhibitor elsewhere sm] }) }
        .not_to change(Popup, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error).to eq("status" => 422, "message" => "Roles include unknown keys: elsewhere, sm",
                               "details" => { "roles" => [ "include unknown keys: elsewhere, sm" ] })
    end

    it "is a 422 with the errors per field", :aggregate_failures do
      expect { call_api(headers, popup: { title: "", frequency: "sometimes", audience: "restricted" }) }.not_to change(Popup, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error["details"]).to include("title" => [ "can't be blank" ], "frequency" => [ "is not included in the list" ],
                                               "roles" => [ "must include at least one role, or show the popup to everyone" ])
    end

    it "is a 400 without popup fields", :aggregate_failures do
      call_api(headers, {})

      expect(response).to have_http_status(:bad_request)
      expect(json_error["message"]).to include("popup")
    end

    it "is a 400, not an error, when popup isn't an object" do
      call_api(headers, popup: "Show closes at 5pm")

      expect(response).to have_http_status(:bad_request)
    end

    it "takes roles as a comma-separated string, like the roles param of the other endpoints" do
      exhibitor && buyer
      call_api(headers, popup: { title: "Exhibitors", audience: "restricted", roles: "exhibitor,buyer" })

      expect(response).to have_http_status(:created)
    end
  end

  describe "PATCH /api/v1/popups/:id" do
    let(:popup) { create(:popup, :active, project: project, title: "Hall B", audience: :restricted, roles: [ exhibitor ]) }

    def call_api(headers, params = { popup: { active: false } }) = patch(api_v1_popup_path(popup), headers:, params:, as: :json)

    it_behaves_like "an authenticated API endpoint"

    it "changes only the fields sent", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(popup.reload).to have_attributes(active: false, title: "Hall B")
      expect(popup.roles).to eq([ exhibitor ])
      expect(json["data"]).to include("active" => false, "state" => "inactive", "roles" => [ "exhibitor" ])
    end

    it "replaces the roles" do
      buyer
      call_api(headers, popup: { roles: [ "buyer" ] })

      expect(popup.reload.roles).to eq([ buyer ])
    end

    it "drops the roles when shown to everyone again", :aggregate_failures do
      call_api(headers, popup: { audience: "everyone" })

      expect(response).to have_http_status(:ok)
      expect(popup.reload.roles).to be_empty
    end

    it "is a 422 for an unknown role key, leaving the popup as it was", :aggregate_failures do
      call_api(headers, popup: { title: "Renamed", roles: %w[buyer] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error["message"]).to eq("Roles include unknown keys: buyer")
      expect(popup.reload).to have_attributes(title: "Hall B", roles: [ exhibitor ])
    end

    it "is a 422 for an invalid change, leaving the roles untouched", :aggregate_failures do
      buyer
      call_api(headers, popup: { title: "", roles: %w[buyer] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error["details"]).to eq("title" => [ "can't be blank" ])
      expect(popup.reload).to have_attributes(title: "Hall B", roles: [ exhibitor ])
    end

    it "is a 422 for an empty role list on a restricted popup, leaving the roles untouched", :aggregate_failures do
      call_api(headers, popup: { roles: [] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(popup.reload.roles).to eq([ exhibitor ])
    end

    it "is a 404 for another project's popup, which it leaves alone", :aggregate_failures do
      other = create(:popup, :active)
      patch api_v1_popup_path(other), headers:, params: { popup: { active: false } }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(other.reload).to be_active
    end
  end

  describe "DELETE /api/v1/popups/:id" do
    let!(:popup) { create(:popup, :restricted, project: project) }

    def call_api(headers, id: popup.id) = delete(api_v1_popup_path(id), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "deletes the popup with its roles and views", :aggregate_failures do
      create(:popup_view, popup: popup)

      expect { call_api(headers) }.to change(Popup, :count).by(-1).and change(PopupView, :count).by(-1).and change(PopupRole, :count).by(-1)
      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
    end

    it "is a 404 for another project's popup, which it keeps", :aggregate_failures do
      other = create(:popup)

      expect { call_api(headers, id: other.id) }.not_to change(Popup, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "routes" do
    [ "/api/v1/popups/new", "/api/v1/popups/1/edit" ].each do |path|
      it "answers GET #{path} in JSON, as it has no HTML forms" do
        get path, headers: headers

        expect(response.media_type).to eq("application/json")
      end
    end
  end
end
