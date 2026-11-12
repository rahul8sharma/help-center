require "rails_helper"

RSpec.describe SyncKnowledgeSourceJob do
  include ActionCable::TestHelper

  let(:source) { create(:knowledge_source) }

  it "syncs the source and refreshes its project's AI pages", :aggregate_failures do
    allow(KnowledgeSources::Sync).to receive(:call)

    described_class.perform_now(source)

    expect(KnowledgeSources::Sync).to have_received(:call).with(source:)
    expect(broadcasts([ source.project.to_gid_param, "ai_agent" ].join(":")).size).to eq(1)
  end

  it "is dropped when the source was deleted first" do
    described_class.perform_later(source)
    source.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
  end
end
