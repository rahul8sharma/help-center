require "rails_helper"

RSpec.describe Articles::SuggestedForPageQuery do
  subject(:results) { described_class.new(project:, path:).call }

  let(:project) { create(:project) }
  let!(:shop_article) { create(:article, :published, project:, title: "Shopping", page_paths: "/v2/shop*") }

  shared_examples "no suggestions" do
    it "returns an empty relation" do
      aggregate_failures do
        expect(results).to be_a(ActiveRecord::Relation)
        expect(results).to be_empty
      end
    end
  end

  context "with a nil path" do
    let(:path) { nil }

    it_behaves_like "no suggestions"
  end

  context "with an empty path" do
    let(:path) { "" }

    it_behaves_like "no suggestions"
  end

  context "with only a query string" do
    let(:path) { "?tab=cart" }

    it_behaves_like "no suggestions"
  end

  context "with a path that no rule matches" do
    let(:path) { "/v2/orders" }

    it_behaves_like "no suggestions"
  end

  context "with a path matching a rule" do
    let(:path) { "/v2/shop/cart?step=2#summary" }

    it "ignores the query string and fragment" do
      expect(results).to eq([ shop_article ])
    end
  end

  context "with a fragment only after the path" do
    let(:path) { "/v2/shop#top" }

    it { is_expected.to eq([ shop_article ]) }
  end

  context "with articles that must not be suggested" do
    let(:path) { "/v2/shop" }

    before do
      create(:article, project:, page_paths: "/v2/shop*")
      create(:article, :archived, project:, page_paths: "/v2/shop*")
      create(:article, :published, page_paths: "/v2/shop*")
    end

    it "excludes drafts, archived articles and other projects" do
      expect(results).to eq([ shop_article ])
    end
  end

  context "with several matching articles" do
    subject(:results) { described_class.new(project:, path: "/v2/shop", limit: 2).call }

    before do
      shop_article.update!(position: 5)
      create(:article, :published, project:, title: "Beta", position: 1, page_paths: "/v2/*")
      create(:article, :published, project:, title: "Alpha", position: 1, page_paths: "/v2/shop")
    end

    it "orders by position then title and honours the limit" do
      expect(results.map(&:title)).to eq(%w[Alpha Beta])
    end
  end
end
