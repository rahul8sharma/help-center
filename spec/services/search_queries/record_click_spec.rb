require "rails_helper"

RSpec.describe SearchQueries::RecordClick do
  let(:article) { create(:article, :published) }
  let(:search) { create(:search_query, project: article.project) }

  it "remembers the clicked article" do
    aggregate_failures do
      expect(described_class.call(article:, search_query_id: search.id.to_s)).to eq(1)
      expect(search.reload.clicked_article).to eq(article)
    end
  end

  it "keeps the first click" do
    first = create(:article, :published, project: article.project)
    search.update!(clicked_article: first)

    aggregate_failures do
      expect(described_class.call(article:, search_query_id: search.id)).to eq(0)
      expect(search.reload.clicked_article).to eq(first)
    end
  end

  it "ignores another project's search" do
    other = create(:search_query)

    described_class.call(article:, search_query_id: other.id)

    expect(other.reload.clicked_article_id).to be_nil
  end

  [ nil, "" ].each do |blank|
    it "does nothing without a search id (#{blank.inspect})" do
      search

      aggregate_failures do
        expect(described_class.call(article:, search_query_id: blank)).to be_nil
        expect(search.reload.clicked_article_id).to be_nil
      end
    end
  end
end
