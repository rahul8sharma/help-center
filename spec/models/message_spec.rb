require "rails_helper"

RSpec.describe Message do
  subject(:message) { build(:message) }

  it { is_expected.to belong_to(:conversation) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:body) }
    it { is_expected.to validate_length_of(:body).is_at_most(1_000) }

    it do
      expect(message).to define_enum_for(:role)
        .with_values(visitor: "visitor", bot: "bot", ai: "ai")
        .backed_by_column_of_type(:string)
        .validating
    end

    it do
      expect(message).to define_enum_for(:status)
        .with_values(pending: "pending", streaming: "streaming", done: "done", failed: "failed")
        .backed_by_column_of_type(:string)
        .validating
    end

    it "lets an AI answer be blank only while it's being written", :aggregate_failures do
      expect(build(:message, :pending)).to be_valid
      expect(build(:message, :pending, status: :streaming)).to be_valid
      expect(build(:message, :ai, body: "")).not_to be_valid
      expect(build(:message, :ai, status: :failed, body: "")).not_to be_valid
    end

    it "allows an AI answer up to 4,000 characters", :aggregate_failures do
      expect(build(:message, :ai, body: "a" * 4_000)).to be_valid
      expect(build(:message, :ai, body: "a" * 4_001)).not_to be_valid
      expect(build(:message, :bot, body: "a" * 1_001)).not_to be_valid
    end
  end

  describe "#answering? and #stalled?" do
    it "is answering while pending or streaming, until it has taken too long", :aggregate_failures do
      fresh = create(:message, :pending)
      streaming = create(:message, :pending, status: :streaming)
      stale = create(:message, :pending, created_at: (Message::STALLED_AFTER + 1.second).ago)

      expect([ fresh, streaming ]).to all(be_answering)
      expect([ fresh, streaming ]).to all(satisfy { |message| !message.stalled? })
      expect(stale).to be_stalled
      expect(stale).not_to be_answering
    end

    it "is neither once done, however old", :aggregate_failures do
      done = create(:message, :ai, created_at: 1.day.ago)
      expect(done).not_to be_answering
      expect(done).not_to be_stalled
    end
  end

  describe "#doc_sources and #lookup_names" do
    it "reads what an AI answer drew on", :aggregate_failures do
      message = build(:message, :ai, sources: { "docs" => [ { "path" => "docs/a.md" } ], "lookups" => [ "My booth" ] })
      expect(message.doc_sources).to eq([ { "path" => "docs/a.md" } ])
      expect(message.lookup_names).to eq([ "My booth" ])
    end

    it "is empty for other messages", :aggregate_failures do
      expect(message.doc_sources).to eq([])
      expect(message.lookup_names).to eq([])
    end
  end

  it "touches the conversation when saved" do
    conversation = create(:conversation, updated_at: 1.day.ago)
    expect { create(:message, conversation:) }.to change { conversation.reload.updated_at }
  end

  describe "#articles" do
    it "is empty when the message suggests none" do
      expect(message.articles).to eq([])
    end

    it "returns the suggested articles in ranked order, skipping deleted ones" do
      first, second, gone = create_list(:article, 3)
      message.article_ids = [ second.id, gone.id, first.id ]
      gone.destroy!
      expect(message.articles).to eq([ second, first ])
    end
  end
end
