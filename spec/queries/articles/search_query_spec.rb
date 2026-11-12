require "rails_helper"

RSpec.describe Articles::SearchQuery do
  subject(:results) { described_class.new(project:, query:).call }

  let(:project) { create(:project) }

  def published_article(**attributes)
    create(:article, :published, project:, **attributes)
  end

  shared_examples "no results" do
    it { is_expected.to eq([]) }
  end

  context "with a blank query" do
    let(:query) { "   " }

    before { published_article(title: "Anything") }

    it_behaves_like "no results"
  end

  context "with a nil query" do
    let(:query) { nil }

    it_behaves_like "no results"
  end

  context "when every term matches" do
    let(:query) { "invoice" }
    let!(:body_match) { published_article(title: "Billing basics", body: "<p>Download an invoice from the orders page.</p>") }
    let!(:title_match) { published_article(title: "Invoice settings", body: "<p>Choose what appears on your documents.</p>") }

    before { published_article(title: "Unrelated", body: "<p>Nothing to see here.</p>") }

    it "ranks title matches above body matches" do
      expect(results).to eq([ title_match, body_match ])
    end

    it "adds a rank" do
      expect(results.map { |article| article.attributes["rank"] }).to all(be_a(Float).and(be_positive))
    end
  end

  context "when only some terms of a question match" do
    let(:query) { "how can I download my bill of lading please" }
    let!(:article) { published_article(title: "Bill of lading", body: "<p>Your bill of lading is on the shipment page.</p>") }

    it "falls back to matching any term" do
      expect(results).to eq([ article ])
    end
  end

  context "with a typo in the title" do
    let(:query) { "bil of ladding" }
    let!(:article) { published_article(title: "Bill of lading") }

    before { published_article(title: "Changing your password") }

    it "falls back to trigram similarity on titles" do
      aggregate_failures do
        expect(results).to eq([ article ])
        expect(results.first.attributes["rank"]).to be >= described_class::FUZZY_THRESHOLD
      end
    end
  end

  context "with a typo in a question that has a question mark" do
    let(:query) { "where is my bil of ladding?" }
    let!(:article) { published_article(title: "Bill of lading") }

    it "still falls back to the titles, reading the ? as text" do
      expect(results).to eq([ article ])
    end
  end

  context "with a typo shorter than the fuzzy minimum" do
    # word_similarity("bil", "Bill of lading") is 0.75, so only the guard keeps this out.
    let(:query) { "bil" }

    before { published_article(title: "Bill of lading") }

    it_behaves_like "no results"
  end

  context "when nothing matches at all" do
    let(:query) { "zebra crossing" }

    before { published_article(title: "Bill of lading") }

    it_behaves_like "no results"
  end

  context "with articles that must never be found" do
    let(:query) { "invoice" }

    before do
      create(:article, project:, title: "Invoice draft")
      create(:article, :archived, project:, title: "Invoice archived")
      create(:article, :published, title: "Invoice elsewhere")
    end

    it "excludes drafts, archived articles and other projects" do
      published = published_article(title: "Invoice published")

      expect(results).to eq([ published ])
    end
  end

  context "with restricted articles" do
    subject(:results) { described_class.new(project:, query: "invoice", roles:).call }

    let(:exhibitor) { create(:role, project:, name: "Exhibitor") }
    let!(:everyone) { published_article(title: "Invoice basics", position: 0) }
    let!(:for_exhibitors) { published_article(title: "Invoice for exhibitors", position: 1, audience: :restricted, roles: [ exhibitor ]) }

    before { published_article(title: "Invoice for buyers", position: 2, audience: :restricted, roles: [ create(:role, project:, name: "Buyer") ]) }

    context "without role keys" do
      let(:roles) { [] }

      it "finds only the articles for everyone" do
        expect(results).to eq([ everyone ])
      end
    end

    context "with one of an article's role keys" do
      let(:roles) { [ "exhibitor" ] }

      it "finds that article too" do
        expect(results).to contain_exactly(everyone, for_exhibitors)
      end
    end

    context "with a role key no article has" do
      let(:roles) { [ "speaker" ] }

      it "finds only the articles for everyone" do
        expect(results).to eq([ everyone ])
      end
    end

    context "with a typo that only the trigram fallback matches" do
      let!(:lading) { published_article(title: "Bill of lading", audience: :restricted, roles: [ exhibitor ]) }

      def fuzzy_results(roles) = described_class.new(project:, query: "bil of ladding", roles:).call

      it "applies the same roles", :aggregate_failures do
        expect(fuzzy_results([])).to eq([])
        expect(fuzzy_results([ "exhibitor" ])).to eq([ lading ])
      end
    end
  end

  context "with the default roles" do
    subject(:results) { described_class.new(project:, query: "invoice").call }

    before { published_article(title: "Invoice for exhibitors", audience: :restricted, roles: [ create(:role, project:, name: "Exhibitor") ]) }

    it_behaves_like "no results"
  end

  context "with a limit" do
    subject(:results) { described_class.new(project:, query: "invoice", limit: 2).call }

    before { 3.times { |n| published_article(title: "Invoice #{n}", position: n) } }

    it "returns at most that many articles" do
      expect(results.map(&:title)).to eq([ "Invoice 0", "Invoice 1" ])
    end
  end
end
