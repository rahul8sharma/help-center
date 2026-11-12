require "rails_helper"

RSpec.describe "API: collections" do
  include_context "an API project"

  def call_api(headers) = get(api_v1_collections_path, headers:)

  it_behaves_like "an authenticated API endpoint"

  describe "GET /api/v1/collections" do
    it "lists the project's collections in order, counting their published articles", :aggregate_failures do
      badges = create(:collection, project: project, name: "Badges", position: 2)
      start = create(:collection, project: project, name: "Getting started", position: 1)
      create_list(:article, 2, :published, project: project, collection: badges)
      create(:article, project: project, collection: badges)
      create(:article, :archived, project: project, collection: start)
      create(:article, :published, project: project, collection: nil)
      create(:collection, name: "Elsewhere")
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"].map { |collection| collection.values_at("id", "article_count") })
        .to eq([ [ "getting-started", 0 ], [ "badges", 2 ] ])
      expect(json["data"].first).to include("name" => "Getting started", "position" => 1, "icon" => "📦")
    end

    it "is an empty list for a project without collections" do
      call_api(headers)

      expect(json).to eq("data" => [])
    end
  end
end
