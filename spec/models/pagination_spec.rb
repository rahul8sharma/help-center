require "rails_helper"

RSpec.describe Pagination do
  let(:project) { create(:project) }
  let(:relation) { project.collections.ordered }

  def paginate(page, per_page: 10) = described_class.new(relation, page: page, per_page: per_page)

  before { 23.times { |i| create(:collection, project: project, name: format("C%02d", i), position: i) } }

  it "pages 10 at a time by default" do
    expect(described_class.new(relation, page: 1).per_page).to eq(10)
  end

  describe "a middle page" do
    subject(:pagination) { paginate("2") }

    it "returns that page's records and its neighbours", :aggregate_failures do
      expect(pagination.records.map(&:name)).to eq((10..19).map { |i| format("C%02d", i) })
      expect(pagination).to have_attributes(page: 2, total_count: 23, total_pages: 3, prev_page: 1, next_page: 3)
      expect(pagination).to have_attributes(first_item: 11, last_item: 20)
      expect(pagination).to be_many_pages
    end
  end

  it "has no previous page on the first page and no next page on the last", :aggregate_failures do
    expect(paginate(1).prev_page).to be_nil
    expect(paginate(3)).to have_attributes(next_page: nil, first_item: 21, last_item: 23)
    expect(paginate(3).records.size).to eq(3)
  end

  it "clamps missing, invalid and out-of-range pages", :aggregate_failures do
    expect(paginate(nil).page).to eq(1)
    expect(paginate("abc").page).to eq(1)
    expect(paginate("-4").page).to eq(1)
    expect(paginate("99").page).to eq(3)
  end

  context "with nothing to page" do
    let(:relation) { Collection.none }

    it "is a single empty page", :aggregate_failures do
      pagination = paginate("5")
      expect(pagination).to have_attributes(page: 1, total_pages: 1, first_item: 0, last_item: 0, prev_page: nil, next_page: nil)
      expect(pagination).not_to be_many_pages
      expect(pagination.series).to eq([ 1 ])
    end
  end

  describe "#series" do
    it "lists every page when there are few" do
      expect(paginate(2).series).to eq([ 1, 2, 3 ])
    end

    it "marks the gaps around the current page's window", :aggregate_failures do
      expect(paginate(5, per_page: 2).series).to eq([ 1, nil, 4, 5, 6, nil, 12 ])
      expect(paginate(1, per_page: 2).series).to eq([ 1, 2, nil, 12 ])
      expect(paginate(12, per_page: 2).series).to eq([ 1, nil, 11, 12 ])
      expect(paginate(3, per_page: 2).series(window: 2)).to eq([ 1, 2, 3, 4, 5, nil, 12 ])
    end

    it "shows a single hidden page instead of a gap", :aggregate_failures do
      expect(paginate(4, per_page: 2).series).to eq([ 1, 2, 3, 4, 5, nil, 12 ])
      expect(paginate(3, per_page: 4).series).to eq([ 1, 2, 3, 4, 5, 6 ])
    end
  end
end
