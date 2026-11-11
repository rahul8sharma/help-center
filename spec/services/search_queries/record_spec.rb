require "rails_helper"

RSpec.describe SearchQueries::Record do
  let(:project) { create(:project) }

  def record(query) = described_class.call(project:, query:, source: :widget, results_count: 2)

  it "records the search" do
    search = record("  Bill   of Lading ")

    expect(search).to be_persisted.and have_attributes(project:, query: "bill of lading", source: "widget", results_count: 2)
  end

  it "truncates long queries to 255 characters" do
    expect(record("a" * 300).query.length).to eq(255)
  end

  it "accepts non-string queries" do
    expect(record(:invoice).query).to eq("invoice")
  end

  [ nil, "", "   " ].each do |blank|
    it "ignores a blank query (#{blank.inspect})" do
      aggregate_failures do
        expect(record(blank)).to be_nil
        expect(SearchQuery.count).to eq(0)
      end
    end
  end
end
