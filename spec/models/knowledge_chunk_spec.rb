require "rails_helper"

RSpec.describe KnowledgeChunk do
  it { is_expected.to belong_to(:knowledge_source) }
  it { is_expected.to belong_to(:project) }

  it "links to its file on GitHub" do
    chunk = build(:knowledge_chunk, knowledge_source: build(:knowledge_source, repository: "acme/docs"), path: "docs/a.md")

    expect(chunk.file_url).to eq("https://github.com/acme/docs/blob/main/docs/a.md")
  end
end
