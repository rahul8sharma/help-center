require "rails_helper"

RSpec.describe "API: article search" do
  include_context "an API project"

  def call_api(headers, params = { q: "badge" }) = get(api_v1_article_search_path, headers:, params:)

  it_behaves_like "an authenticated API endpoint"

  describe "GET /api/v1/articles/search" do
    let(:exhibitor) { create(:role, project: project, key: "exhibitor") }

    before do
      create(:article, :published, project: project, title: "Print your badge", body: "<p>Badges come from the kiosk.</p>")
      create(:article, :published, project: project, title: "Exhibitor badges", audience: :restricted, roles: [ exhibitor ],
                                   body: "<p>Collect exhibitor badges at hall A.</p>")
      create(:article, project: project, title: "Draft badge rules")
      create(:article, :published, project: project, title: "Parking", body: "<p>Park in lot C.</p>")
      create(:article, :published, title: "Another project's badge")
    end

    it "finds the published articles for everyone, as summaries", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"].pluck("id")).to eq([ "print-your-badge" ])
      expect(json["data"].first).to include("collection" => nil, "roles" => [], "status" => "published")
      expect(json).not_to have_key("meta")
    end

    it "adds the articles for the given roles, comma-separated", :aggregate_failures do
      call_api(headers, q: "badge", roles: "Exhibitor,buyer")

      expect(json["data"].pluck("id")).to contain_exactly("print-your-badge", "exhibitor-badges")
      expect(json["data"].find { |article| article["id"] == "exhibitor-badges" }["roles"]).to eq([ "exhibitor" ])
    end

    it "takes the roles as an array too" do
      call_api(headers, q: "badge", roles: [ "exhibitor" ])

      expect(json["data"].pluck("id")).to contain_exactly("print-your-badge", "exhibitor-badges")
    end

    it "returns at most 10 articles" do
      11.times { |n| create(:article, :published, project: project, title: "Badge pickup #{n}") }
      call_api(headers)

      expect(json["data"].size).to eq(10)
    end

    it "is an empty list when nothing matches" do
      call_api(headers, q: "zzzzqqqq")

      expect(json).to eq("data" => [])
    end

    [ {}, { q: "" }, { q: "   " } ].each do |params|
      it "is a 400 without q (#{params.inspect})", :aggregate_failures do
        call_api(headers, params)

        expect(response).to have_http_status(:bad_request)
        expect(json_error).to include("status" => 400, "message" => a_string_including("param is missing or the value is empty"))
      end
    end
  end
end
