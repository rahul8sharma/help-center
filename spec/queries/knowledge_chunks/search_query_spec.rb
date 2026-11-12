require "rails_helper"

RSpec.describe KnowledgeChunks::SearchQuery do
  let(:project) { create(:project) }
  let(:source) { create(:knowledge_source, project:) }
  let!(:heading_match) { create(:knowledge_chunk, knowledge_source: source, heading: "Badge printing", content: "Use the printer.") }
  let!(:content_match) { create(:knowledge_chunk, knowledge_source: source, heading: "Front desk", content: "Badges are at the front desk.") }

  before { create(:knowledge_chunk, heading: "Badge printing elsewhere") }

  def search(query, limit: 4) = described_class.new(project:, query:, limit:).call

  it "finds this project's sections, headings ranked first" do
    expect(search("badges")).to eq([ heading_match, content_match ])
  end

  it "falls back to any term when not every term matches" do
    expect(search("where do I print badge stickers")).to include(heading_match)
  end

  it "keeps to the limit" do
    expect(search("badge", limit: 1)).to eq([ heading_match ])
  end

  it "finds nothing for a blank query or no match", :aggregate_failures do
    expect(search("  ")).to eq([])
    expect(search("zebra")).to eq([])
  end
end
