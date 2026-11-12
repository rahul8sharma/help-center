require "rails_helper"

RSpec.describe KnowledgeSources::Sync do
  let(:project) { create(:project) }
  let(:source) { create(:knowledge_source, project:, paths: [ "README.md", "docs/**", "guides/*.txt" ], last_error: "old") }
  let(:now) { Time.zone.local(2026, 11, 12, 9, 0, 0) }
  let(:files) do
    {
      "README.md" => "# Welcome\nStart here.",
      "docs/booths.md" => "# Booths\nFind your booth.",
      "docs/deep/Badges.MD" => "# Badges\nPrint them.",
      "docs/app.rb" => "puts 'code is never read'",
      "guides/setup.txt" => "Plug it in.",
      "guides/deep/skip.txt" => "Not matched",
      "src/notes.md" => "Not under a path",
      "docs/broken.md" => "caf\xC3 au lait".b
    }
  end
  let(:archive) { FakeArchive.new(files) }

  FakeEntry = Data.define(:text) do
    def header = Struct.new(:size).new(text.bytesize)
    def read = text.dup
  end

  FakeArchive = Data.define(:files) do
    def each_file = files.each { |path, text| yield path, FakeEntry.new(text) }
  end

  def sync = described_class.call(source:, archive:, now:)

  it "replaces the chunks with the docs under its paths, and is ready", :aggregate_failures do
    create(:knowledge_chunk, knowledge_source: source, heading: "Stale")
    sync

    expect(source.chunks.order(:position).pluck(:path, :heading, :content)).to eq([
      [ "README.md", "Welcome", "Start here." ], [ "docs/booths.md", "Booths", "Find your booth." ],
      [ "docs/deep/Badges.MD", "Badges", "Print them." ], [ "guides/setup.txt", "setup.txt", "Plug it in." ],
      [ "docs/broken.md", "broken.md", "caf au lait" ]
    ])
    expect(source.chunks.pluck(:project_id).uniq).to eq([ project.id ])
    expect(source.reload).to have_attributes(status: "ready", chunks_count: 5, last_synced_at: now, last_error: nil)
  end

  it "skips files that are too big, and stops at MAX_FILES and MAX_CHUNKS", :aggregate_failures do
    stub_const("#{described_class}::MAX_FILE_BYTES", 15)
    sync
    expect(source.chunks.pluck(:path)).to eq([ "guides/setup.txt", "docs/broken.md" ])

    stub_const("#{described_class}::MAX_FILE_BYTES", 1_000)
    stub_const("#{described_class}::MAX_FILES", 2)
    sync
    expect(source.chunks.pluck(:path)).to eq([ "README.md", "docs/booths.md" ])

    stub_const("#{described_class}::MAX_FILES", 300)
    stub_const("#{described_class}::MAX_CHUNKS", 1)
    sync
    expect(source.chunks.pluck(:path)).to eq([ "README.md" ])
  end

  context "when nothing matches" do
    let(:files) { { "app.rb" => "code" } }

    it "is ready with no chunks" do
      sync
      expect(source.reload).to have_attributes(status: "ready", chunks_count: 0)
    end
  end

  context "when the download fails" do
    let(:archive) { instance_double(KnowledgeSources::GithubArchive) }

    it "records why and keeps the chunks it had", :aggregate_failures do
      create(:knowledge_chunk, knowledge_source: source)
      allow(archive).to receive(:each_file).and_raise(KnowledgeSources::GithubArchive::Error, "GitHub answered 500.")
      sync

      expect(source.reload).to have_attributes(status: "failed", last_error: "GitHub answered 500.")
      expect(source.chunks.count).to eq(1)
    end
  end

  it "downloads from GitHub by default" do
    allow(KnowledgeSources::GithubArchive).to receive(:new).with(source).and_return(archive)

    described_class.call(source:)

    expect(source.reload).to be_ready
  end
end
