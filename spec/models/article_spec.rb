require "rails_helper"

RSpec.describe Article do
  subject(:article) { build(:article) }

  it_behaves_like "sluggable", :title

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to belong_to(:collection).optional }
    it { is_expected.to have_many(:feedbacks).class_name("ArticleFeedback").dependent(:delete_all) }
    it { is_expected.to have_rich_text(:body) }
    it { is_expected.to have_many(:article_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:roles).through(:article_roles) }
  end

  it_behaves_like "a role audience"

  describe ".visible_to" do
    it "keeps the rest of the chain" do
      project = create(:project)
      exhibitor = create(:role, project: project, key: "exhibitor")
      create(:article, project: project, audience: :restricted, roles: [ exhibitor ])
      published = create(:article, :published, project: project, audience: :restricted, roles: [ exhibitor ])

      expect(project.articles.published.visible_to(%w[exhibitor])).to contain_exactly(published)
    end
  end

  describe "published_at" do
    it "is stamped the first time the article is saved as published", :aggregate_failures do
      article = create(:article, status: :published)
      expect(article.published_at).to be_within(1.minute).of(Time.current)

      first = article.published_at
      article.update!(status: :draft)
      article.update!(status: :published)
      expect(article.published_at).to eq(first)
    end

    it "stays empty for a draft" do
      expect(create(:article).published_at).to be_nil
    end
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
end
