require "rails_helper"

RSpec.describe Article do
  subject(:article) { build(:article) }

  it_behaves_like "sluggable", :title

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to belong_to(:collection).optional }
    it { is_expected.to belong_to(:author).class_name("User") }
    it { is_expected.to have_many(:page_rules).class_name("ArticlePageRule").dependent(:delete_all) }
    it { is_expected.to have_many(:feedbacks).class_name("ArticleFeedback").dependent(:delete_all) }
    it { is_expected.to have_rich_text(:body) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:title) }
    it { is_expected.to validate_numericality_of(:position).only_integer.is_greater_than_or_equal_to(0) }

    it do
      expect(article).to define_enum_for(:status)
        .with_values(draft: "draft", published: "published", archived: "archived")
        .backed_by_column_of_type(:string)
        .validating
    end

    it "requires a slug unique within the project", :aggregate_failures do
      existing = create(:article, slug: "invoices")
      article.assign_attributes(project: existing.project, slug: "invoices")
      expect(article).not_to be_valid
      expect(article.errors[:slug]).to include("has already been taken")
    end

    it "allows the same slug in another project" do
      create(:article, slug: "invoices")
      article.slug = "invoices"
      expect(article).to be_valid
    end

    describe "collection" do
      it "is valid without a collection" do
        article.collection = nil
        expect(article).to be_valid
      end

      it "is valid with a collection from the same project" do
        article.collection = build(:collection, project: article.project)
        expect(article).to be_valid
      end

      it "is invalid with a collection from another project", :aggregate_failures do
        article.collection = create(:collection)
        expect(article).not_to be_valid
        expect(article.errors[:collection]).to include("must belong to the same project")
      end
    end
  end

  it "stores the body as plain text for search on save" do
    article.body = "<p>Upload your <strong>bill of lading</strong></p>"
    article.save!
    expect(article.reload.body_plain).to eq("Upload your bill of lading")
  end

  describe ".ordered" do
    it "orders by position, then title" do
      project = create(:project)
      second = create(:article, project:, position: 1, title: "Alpha", slug: "alpha-later")
      first_b = create(:article, project:, position: 0, title: "Beta")
      first_a = create(:article, project:, position: 0, title: "Alpha")
      expect(described_class.ordered).to eq([ first_a, first_b, second ])
    end
  end

  describe "#page_paths" do
    it "is empty without page rules" do
      expect(article.page_paths).to eq("")
    end

    it "lists the patterns one per line, leaving out rules being removed" do
      article.page_paths = "/orders*\n/invoices\n/shop"
      article.page_rules.find { |rule| rule.path_pattern == "/invoices" }.mark_for_destruction
      expect(article.page_paths).to eq("/orders*\n/shop")
    end
  end

  describe "#page_paths=" do
    let(:article) { create(:article, page_paths: "/orders*\n/invoices") }

    it "builds rules for new patterns, ignoring blank lines, surrounding space and duplicates" do
      article = build(:article)
      article.page_paths = "  /orders*  \n\n/invoices\r\n/orders*\n   \n"
      expect(article.page_rules.map(&:path_pattern)).to eq([ "/orders*", "/invoices" ])
    end

    it "keeps existing rules that are still wanted and marks the rest for destruction", :aggregate_failures do
      article.page_paths = "/invoices\n/shop"
      kept, removed = article.page_rules.partition { |rule| rule.path_pattern == "/invoices" }
      expect(kept.map(&:persisted?)).to eq([ true ])
      expect(kept.map(&:marked_for_destruction?)).to eq([ false ])
      expect(removed.find { |rule| rule.path_pattern == "/orders*" }).to be_marked_for_destruction
      expect(removed.find { |rule| rule.path_pattern == "/shop" }).to be_new_record
    end

    it "persists the change on save" do
      article.update!(page_paths: "/invoices\n/shop")
      expect(article.reload.page_rules.pluck(:path_pattern)).to contain_exactly("/invoices", "/shop")
    end

    it "removes every rule when given nil" do
      article.update!(page_paths: nil)
      expect(article.reload.page_rules).to be_empty
    end
  end
end
