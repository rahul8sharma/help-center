require "rails_helper"

RSpec.describe ArticleFeedbacks::Record do
  let(:article) { create(:article, :published) }
  let(:visitor_token) { SecureRandom.uuid }

  def record(reaction) = described_class.call(article:, visitor_token:, reaction:)

  it "records a reaction" do
    aggregate_failures do
      expect(record(:happy)).to be(true)
      expect(article.feedbacks.sole).to have_attributes(visitor_token:, reaction: "happy")
    end
  end

  it "replaces the visitor's earlier reaction" do
    record("happy")

    aggregate_failures do
      expect { record("sad") }.not_to change(ArticleFeedback, :count)
      expect(article.feedbacks.sole.reaction).to eq("sad")
    end
  end

  it "keeps other visitors' reactions" do
    create(:article_feedback, article:, reaction: :neutral)

    expect { record("happy") }.to change(ArticleFeedback, :count).by(1)
  end

  it "rejects an unknown reaction" do
    aggregate_failures do
      expect(record("angry")).to be(false)
      expect(record(nil)).to be(false)
      expect(ArticleFeedback.count).to eq(0)
    end
  end
end
