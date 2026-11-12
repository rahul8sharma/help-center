require "rails_helper"

RSpec.describe Widget::AnswerQuestion do
  let(:project) { create(:project) }
  let(:conversation) { create(:conversation, project:, resolved_at: 1.hour.ago) }

  context "with collaborator doubles" do
    let(:found) { [] }
    let(:query) { instance_double(Articles::SearchQuery, call: found) }
    let(:search) { class_double(Articles::SearchQuery, new: query) }
    let(:recorder) { class_double(SearchQueries::Record, call: nil) }

    subject(:result) { described_class.call(conversation:, question: "  How do I   export? ", search:, recorder:) }

    context "when articles match" do
      let(:found) { create_list(:article, 2, :published, project:) }

      it "replies with the matching articles" do
        aggregate_failures do
          expect(result.reply).to have_attributes(role: "bot", body: described_class::FOUND, article_ids: found.map(&:id))
          expect(search).to have_received(:new).with(project:, query: "How do I export?", roles: [], limit: described_class::MAX_SUGGESTIONS)
          expect(recorder).to have_received(:call).with(project:, query: "How do I export?", results_count: 2)
        end
      end
    end

    context "with the visitor's role keys" do
      subject(:result) { described_class.call(conversation:, question: "export", roles: [ "exhibitor" ], search:, recorder:) }

      it "searches only what those roles may see" do
        result

        expect(search).to have_received(:new).with(project:, query: "export", roles: [ "exhibitor" ], limit: described_class::MAX_SUGGESTIONS)
      end
    end

    context "when nothing matches" do
      it "offers to contact the team" do
        aggregate_failures do
          expect(result.reply).to have_attributes(role: "bot", body: described_class::NOT_FOUND, article_ids: [])
          expect(recorder).to have_received(:call).with(hash_including(results_count: 0))
        end
      end
    end

    it "records the visitor's question and reopens the conversation" do
      aggregate_failures do
        expect(result).to be_a(described_class::Result)
        expect(result.question).to have_attributes(role: "visitor", body: "How do I export?", conversation:)
        expect(conversation.messages).to eq([ result.question, result.reply ])
        expect(conversation.reload.resolved_at).to be_nil
      end
    end

    it "saves nothing when recording the search fails" do
      allow(recorder).to receive(:call).and_raise(ActiveRecord::RecordInvalid)

      aggregate_failures do
        expect { result }.to raise_error(ActiveRecord::RecordInvalid)
        expect(conversation.messages.reload).to be_empty
        expect(conversation.reload.resolved_at).to be_present
      end
    end
  end

  context "with the real search and recorder" do
    let!(:article) { create(:article, :published, project:, title: "Exporting orders") }

    it "answers from the published articles and records the widget search" do
      result = described_class.call(conversation:, question: "export")

      aggregate_failures do
        expect(result.reply.articles).to eq([ article ])
        expect(project.search_queries.sole).to have_attributes(query: "export", results_count: 1)
      end
    end

    context "with a restricted article" do
      let!(:restricted) do
        create(:article, :published, project:, title: "Exporting exhibitor leads", audience: :restricted,
                                     roles: [ create(:role, project:, name: "Exhibitor") ])
      end

      it "suggests it only to a visitor with one of its roles" do
        aggregate_failures do
          expect(described_class.call(conversation:, question: "export").reply.articles).to eq([ article ])
          expect(described_class.call(conversation:, question: "export", roles: [ "exhibitor" ]).reply.articles)
            .to contain_exactly(article, restricted)
        end
      end
    end
  end
end
