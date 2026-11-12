require "rails_helper"

RSpec.describe KnowledgeSource do
  subject(:source) { build(:knowledge_source) }

  it { is_expected.to belong_to(:project) }
  it { is_expected.to have_many(:chunks).class_name("KnowledgeChunk").dependent(:delete_all) }
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:name).is_at_most(100) }
  it { is_expected.to define_enum_for(:status).with_values(pending: "pending", syncing: "syncing", ready: "ready", failed: "failed").backed_by_column_of_type(:string).validating }

  it "defaults to the main branch, the README and docs folder, waiting to sync" do
    expect(described_class.new).to have_attributes(branch: "main", paths: [ "README.md", "docs/**" ], status: "pending", chunks_count: 0)
  end

  it "takes owner/name or a pasted GitHub address", :aggregate_failures do
    [ "acme/docs", " https://github.com/acme/docs.git ", "github.com/acme/docs/" ].each do |repository|
      expect(build(:knowledge_source, repository:).repository).to eq("acme/docs")
    end
    [ "acme", "acme/docs/extra", "acme docs/x", "../docs", "acme/..", "./x", "acme/." ].each do |repository|
      expect(build(:knowledge_source, repository:)).not_to be_valid, repository
    end
  end

  it "is one source per repository and branch in a project", :aggregate_failures do
    create(:knowledge_source, project: source.project, repository: "acme/docs")

    expect(build(:knowledge_source, project: source.project, repository: "acme/docs")).not_to be_valid
    expect(build(:knowledge_source, project: source.project, repository: "acme/docs", branch: "next")).to be_valid
    expect(build(:knowledge_source, repository: "acme/docs")).to be_valid
  end

  it "needs a branch name and at least one path", :aggregate_failures do
    expect(build(:knowledge_source, branch: "release/1.0")).to be_valid
    expect(build(:knowledge_source, branch: "bad branch")).not_to be_valid
    expect(build(:knowledge_source, paths: [ " ", "" ])).not_to be_valid
  end

  it "edits paths as lines of text, tidied", :aggregate_failures do
    source.paths_text = "/docs/**\n README.md ,guides/*.md\n\ndocs/**"

    expect(source.paths).to eq([ "docs/**", "README.md", "guides/*.md" ])
    expect(source.paths_text).to eq("docs/**\nREADME.md\nguides/*.md")
  end

  it "tidies the name, branch and token", :aggregate_failures do
    source.assign_attributes(name: " Docs ", branch: " main ", access_token: " ")
    expect(source).to have_attributes(name: "Docs", branch: "main", access_token: nil)
  end

  it "links to the repository and its files" do
    source.assign_attributes(repository: "acme/docs", branch: "next")

    expect([ source.url, source.file_url("docs/a.md") ]).to eq([ "https://github.com/acme/docs", "https://github.com/acme/docs/blob/next/docs/a.md" ])
  end

  it "lists by name" do
    later = create(:knowledge_source, name: "Zeta")
    earlier = create(:knowledge_source, name: "Alpha")

    expect(described_class.ordered).to eq([ earlier, later ])
  end
end
