require "rails_helper"

RSpec.describe SearchQueries::TopTermsQuery do
  let(:project) { create(:project) }

  before do
    create_list(:search_query, 3, project:, query: "invoice", results_count: 2)
    create_list(:search_query, 2, project:, query: "refund", results_count: 0)
    create_list(:search_query, 2, project:, query: "bill of lading", results_count: 0)
    create(:search_query, project:, query: "export", results_count: 1)
    create_list(:search_query, 5, project:, query: "old term", created_at: 31.days.ago)
    create_list(:search_query, 5, query: "other project")
  end

  it "counts this project's recent terms, most frequent first then alphabetically" do
    expect(described_class.new(project:).call.to_a).to eq([ [ "invoice", 3 ], [ "bill of lading", 2 ], [ "refund", 2 ], [ "export", 1 ] ])
  end

  it "only counts searches that found nothing when unanswered" do
    expect(described_class.new(project:, unanswered: true).call).to eq("bill of lading" => 2, "refund" => 2)
  end

  it "honours a custom window and limit" do
    expect(described_class.new(project:, since: 60.days.ago, limit: 2).call).to eq("old term" => 5, "invoice" => 3)
  end
end
