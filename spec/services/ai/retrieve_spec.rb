require "rails_helper"

RSpec.describe Ai::Retrieve do
  let(:project) { create(:project) }
  let(:agent) { create(:ai_agent, project:) }
  let!(:article) { create(:article, :published, project:, title: "Finding your booth") }
  let!(:restricted) do
    create(:article, :published, project:, title: "Booth upgrades", audience: :restricted, roles: [ create(:role, project:, name: "Exhibitor") ])
  end
  let!(:chunk) { create(:knowledge_chunk, knowledge_source: create(:knowledge_source, project:), heading: "Booth numbers") }

  before { create(:knowledge_chunk, heading: "Booth elsewhere") }

  it "finds articles the visitor may see and this project's doc sections", :aggregate_failures do
    knowledge = described_class.call(agent:, question: "booth")

    expect(knowledge.articles).to eq([ article ])
    expect(knowledge.chunks).to eq([ chunk ])
    expect(described_class.call(agent:, question: "booth", roles: [ "exhibitor" ]).articles).to contain_exactly(article, restricted)
  end

  it "leaves articles out when the agent doesn't use them" do
    agent.update!(use_articles: false)

    expect(described_class.call(agent:, question: "booth")).to have_attributes(articles: [], chunks: [ chunk ])
  end

  it "keeps to the limits" do
    4.times { |i| create(:article, :published, project:, title: "Booth guide #{i}") }

    expect(described_class.call(agent:, question: "booth").articles.size).to eq(described_class::MAX_ARTICLES)
  end
end
