require "rails_helper"

RSpec.describe Widget::ResolveConversation do
  let(:conversation) { create(:conversation) }
  let(:now) { Time.zone.local(2026, 5, 4, 10, 30) }

  it "marks the conversation resolved and says goodbye" do
    message = described_class.call(conversation:, clock: class_double(Time, current: now))

    aggregate_failures do
      expect(conversation.reload.resolved_at).to eq(now)
      expect(message).to have_attributes(role: "bot", body: described_class::REPLY, conversation:)
      expect(message).to be_persisted
    end
  end

  it "uses the real clock by default" do
    freeze_time do
      described_class.call(conversation:)

      expect(conversation.reload.resolved_at).to eq(Time.current)
    end
  end
end
