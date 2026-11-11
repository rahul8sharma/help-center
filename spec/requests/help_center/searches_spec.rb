require "rails_helper"

RSpec.describe "Help center search" do
  let(:project) { create(:project) }

  before do
    create(:article, :published, project: project, title: "Downloading your bill of lading", body: "<p>Press <b>Download PDF</b> on the bill of lading page.</p>")
  end

  it "shows ranked results with highlighted snippets and click-tracking links" do
    get help_center_search_path(project.slug, q: "bill of lading <script>")

    search_query = project.search_queries.last
    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("1 result", "<mark>bill</mark>", "sq=#{search_query.id}")
      expect(response.body).not_to include("<script>")
      expect(search_query).to have_attributes(source: "site", results_count: 1)
    end
  end

  it "says when nothing matches and records the gap" do
    get help_center_search_path(project.slug, q: "zzzz qqqq")

    aggregate_failures do
      expect(response.body).to include("No results for")
      expect(project.search_queries.last.results_count).to eq(0)
    end
  end

  it "prompts for a query without recording one" do
    expect { get help_center_search_path(project.slug) }.not_to change(SearchQuery, :count)
    expect(response.body).to include("Type a question")
  end
end
