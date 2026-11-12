require "rails_helper"

RSpec.describe Widget::SuggestArticles do
  let(:project) { create(:project) }

  context "with collaborator doubles" do
    let(:found) { [] }
    let(:query) { instance_double(Articles::SearchQuery, call: found) }
    let(:search) { class_double(Articles::SearchQuery, new: query) }
    let(:recorder) { class_double(SearchQueries::Record, call: nil) }

    def suggest(roles: []) = described_class.call(project:, question: "How do I export?", roles:, search:, recorder:)

    context "when articles match" do
      let(:found) { create_list(:article, 2, :published, project:) }

      it "suggests them and records the search", :aggregate_failures do
        expect(suggest).to eq(body: described_class::FOUND, article_ids: found.map(&:id))
        expect(search).to have_received(:new).with(project:, query: "How do I export?", roles: [], limit: described_class::MAX_SUGGESTIONS)
        expect(recorder).to have_received(:call).with(project:, query: "How do I export?", results_count: 2)
      end
    end

    it "searches only what the visitor's roles may see" do
      suggest(roles: [ "exhibitor" ])

      expect(search).to have_received(:new).with(hash_including(roles: [ "exhibitor" ]))
    end

    it "offers to contact the team when nothing matches", :aggregate_failures do
      expect(suggest).to eq(body: described_class::NOT_FOUND, article_ids: [])
      expect(recorder).to have_received(:call).with(hash_including(results_count: 0))
    end
  end

  context "with the real search and recorder" do
    let!(:article) { create(:article, :published, project:, title: "Exporting orders") }
    let!(:restricted) do
      create(:article, :published, project:, title: "Exporting exhibitor leads", audience: :restricted,
                                   roles: [ create(:role, project:, name: "Exhibitor") ])
    end

    it "suggests published articles the visitor may see, and logs the search", :aggregate_failures do
      expect(described_class.call(project:, question: "export")[:article_ids]).to eq([ article.id ])
      expect(described_class.call(project:, question: "export", roles: [ "exhibitor" ])[:article_ids]).to contain_exactly(article.id, restricted.id)
      expect(project.search_queries.pluck(:query, :results_count)).to contain_exactly([ "export", 1 ], [ "export", 2 ])
    end
  end
end
