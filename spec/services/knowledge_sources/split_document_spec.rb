require "rails_helper"

RSpec.describe KnowledgeSources::SplitDocument do
  def split(text, path: "docs/guide.md") = described_class.call(path:, text:)

  it "splits a document into sections under their headings, the start under the file name" do
    text = "Intro text\n\n# Booths ##\nFind your booth.\n\n## Badges\nPrint badges.\n##### Too deep stays text\n#nospace"

    expect(split(text)).to eq([ [ "guide.md", "Intro text" ], [ "Booths", "Find your booth." ],
                                [ "Badges", "Print badges.\n##### Too deep stays text\n#nospace" ] ])
  end

  it "skips empty sections" do
    expect(split("# One\n\n\n# Two\ntext")).to eq([ [ "Two", "text" ] ])
  end

  it "cuts long sections between paragraphs, never past MAX_LENGTH", :aggregate_failures do
    paragraphs = [ "a" * 700, "b" * 700, "c" * 700, "d" * 2_000 ]
    pieces = split(paragraphs.join("\n\n")).map(&:last)

    expect(pieces.map(&:length)).to eq([ 1_402, 700, described_class::MAX_LENGTH ])
    expect(pieces).to all(satisfy { |piece| piece.length <= described_class::MAX_LENGTH })
    expect(pieces.first).to eq("#{'a' * 700}\n\n#{'b' * 700}")
  end

  it "is empty for an empty document" do
    expect(split("")).to eq([])
  end
end
