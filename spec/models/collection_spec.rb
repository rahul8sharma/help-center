require "rails_helper"

RSpec.describe Collection do
  subject(:collection) { build(:collection) }

  it_behaves_like "sluggable", :name

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:articles).dependent(:nullify) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_numericality_of(:position).only_integer.is_greater_than_or_equal_to(0) }

    it "requires a slug unique within the project", :aggregate_failures do
      existing = create(:collection, slug: "billing")
      collection.assign_attributes(project: existing.project, slug: "billing")
      expect(collection).not_to be_valid
      expect(collection.errors[:slug]).to include("has already been taken")
    end

    it "allows the same slug in another project" do
      create(:collection, slug: "billing")
      collection.slug = "billing"
      expect(collection).to be_valid
    end
  end

  describe ".ordered" do
    it "orders by position, then name" do
      project = create(:project)
      second = create(:collection, project:, position: 1, name: "Alpha", slug: "alpha-later")
      first_b = create(:collection, project:, position: 0, name: "Beta")
      first_a = create(:collection, project:, position: 0, name: "Alpha")
      expect(described_class.ordered).to eq([ first_a, first_b, second ])
    end
  end
end
