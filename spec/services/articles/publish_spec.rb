require "rails_helper"

RSpec.describe Articles::Publish do
  let(:now) { Time.zone.local(2026, 5, 4, 10, 30) }
  let(:clock) { class_double(Time, current: now) }

  it "publishes a draft, stamping published_at from the clock" do
    article = create(:article)

    aggregate_failures do
      expect(described_class.call(article:, clock:)).to eq(article)
      expect(article.reload).to have_attributes(status: "published", published_at: now)
    end
  end

  it "keeps the original published_at when republishing" do
    first_published = 3.days.ago.change(usec: 0)
    article = create(:article, :archived, published_at: first_published)

    described_class.call(article:, clock:)

    expect(article.reload).to have_attributes(status: "published", published_at: first_published)
  end

  it "uses the real clock by default" do
    article = create(:article)

    freeze_time do
      described_class.call(article:)

      expect(article.reload.published_at).to eq(Time.current)
    end
  end

  it "raises when the article is invalid" do
    article = create(:article)
    article.title = ""

    expect { described_class.call(article:, clock:) }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
