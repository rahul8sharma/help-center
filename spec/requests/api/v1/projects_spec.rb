require "rails_helper"

RSpec.describe "API: project" do
  include_context "an API project"

  def call_api(headers) = get(api_v1_project_path, headers:)

  it_behaves_like "an authenticated API endpoint"

  describe "GET /api/v1/project" do
    it "shows the project the key belongs to, without its secrets", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(json["data"]).to include("id" => "oneview", "name" => "OneView", "widget_key" => project.widget_key, "enabled" => true)
      expect(response.body).not_to include(project.api_key)
      expect(response.body).not_to include(project.identity_secret)
    end

    it "shows the project of whichever key is sent" do
      other = create(:project, name: "Analytics")
      call_api(api_headers(other))

      expect(json.dig("data", "id")).to eq("analytics")
    end

    it "accepts the Token scheme too" do
      call_api({ "Authorization" => %(Token token="#{project.api_key}") })

      expect(response).to have_http_status(:ok)
    end

    it "notes a use of the key at most once a minute", :aggregate_failures do
      used = 30.seconds.ago.change(usec: 0)
      project.update_column(:api_key_last_used_at, used)
      call_api(headers)
      expect(project.reload.api_key_last_used_at).to eq(used)

      travel 1.minute do
        call_api(headers)
        expect(project.reload.api_key_last_used_at).to be > used
      end
    end

    it "answers too many requests in JSON", :aggregate_failures do
      allow(Api::V1::BaseController.cache_store).to receive(:increment).and_return(301)
      call_api(headers)

      expect(response).to have_http_status(:too_many_requests)
      expect(json_error).to eq("status" => 429, "message" => "Too many requests: the limit is 300 a minute.")
    end
  end
end
