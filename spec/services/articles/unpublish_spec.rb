require "rails_helper"

RSpec.describe Articles::Unpublish do
  it "returns a published article to draft, keeping its published_at" do
    article = create(:article, :published)
    published_at = article.published_at

    aggregate_failures do
      expect(described_class.call(article:)).to eq(article)
      expect(article.reload).to have_attributes(status: "draft", published_at:)
    end
  end
end
