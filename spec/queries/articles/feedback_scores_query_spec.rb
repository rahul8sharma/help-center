require "rails_helper"

RSpec.describe Articles::FeedbackScoresQuery do
  subject(:results) { described_class.new(project:).call.to_a }

  let(:project) { create(:project) }

  def article_with(title:, **reactions)
    create(:article, project:, title:).tap do |article|
      reactions.each { |reaction, count| create_list(:article_feedback, count, article:, reaction:) }
    end
  end

  it "counts each reaction per article, least liked first" do
    loved = article_with(title: "Loved", happy: 3)
    disliked = article_with(title: "Disliked", sad: 2, neutral: 1, happy: 1)
    article_with(title: "Ignored")

    aggregate_failures do
      expect(results).to eq([ disliked, loved ])
      expect(results.first.attributes.values_at("happy_count", "neutral_count", "sad_count", "total_count")).to eq([ 1, 1, 2, 4 ])
      expect(results.last.attributes.values_at("happy_count", "neutral_count", "sad_count", "total_count")).to eq([ 3, 0, 0, 3 ])
    end
  end

  it "breaks ties on sad count by total, then by title" do
    busier = article_with(title: "Zeta", sad: 1, happy: 2)
    alphabetical_first = article_with(title: "Alpha", sad: 1)
    alphabetical_second = article_with(title: "Beta", sad: 1)

    expect(results).to eq([ busier, alphabetical_first, alphabetical_second ])
  end

  it "ignores other projects' articles" do
    create(:article_feedback, reaction: :sad)

    expect(results).to be_empty
  end

  it "honours the limit" do
    article_with(title: "One", sad: 2)
    article_with(title: "Two", sad: 1)

    expect(described_class.new(project:, limit: 1).call.map(&:title)).to eq([ "One" ])
  end
end
