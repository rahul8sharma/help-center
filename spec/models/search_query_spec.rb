require "rails_helper"

RSpec.describe SearchQuery do
  subject(:search_query) { build(:search_query) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to belong_to(:clicked_article).class_name("Article").optional }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:query) }
    it { is_expected.to validate_length_of(:query).is_at_most(255) }
    it { is_expected.to validate_numericality_of(:results_count).only_integer.is_greater_than_or_equal_to(0) }

    it do
      expect(search_query).to define_enum_for(:source)
        .with_values(site: "site", widget: "widget")
        .backed_by_column_of_type(:string)
        .validating
    end
  end

  it "squishes and downcases the query" do
    search_query.query = "  Bill   OF\tLading "
    expect(search_query.query).to eq("bill of lading")
  end

  describe "scopes" do
    it ".unanswered returns queries with no results" do
      unanswered = create(:search_query, results_count: 0)
      create(:search_query, results_count: 3)
      expect(described_class.unanswered).to contain_exactly(unanswered)
    end

    it ".since returns queries made at or after the given time" do
      recent = create(:search_query, created_at: 1.day.ago)
      create(:search_query, created_at: 10.days.ago)
      expect(described_class.since(7.days.ago)).to contain_exactly(recent)
    end
  end
end
