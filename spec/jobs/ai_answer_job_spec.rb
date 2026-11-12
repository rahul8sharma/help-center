require "rails_helper"

RSpec.describe AiAnswerJob do
  let(:message) { create(:message, :pending) }

  it "writes the answer for the verified user and roles" do
    allow(Ai::ReplyToMessage).to receive(:call)

    described_class.perform_now(message, user_id: "42", roles: [ "exhibitor" ])

    expect(Ai::ReplyToMessage).to have_received(:call).with(message:, user_id: "42", roles: [ "exhibitor" ])
  end

  it "uses no user and no roles by default" do
    allow(Ai::ReplyToMessage).to receive(:call)

    described_class.perform_now(message)

    expect(Ai::ReplyToMessage).to have_received(:call).with(message:, user_id: nil, roles: [])
  end

  it "is dropped when the conversation was deleted first" do
    described_class.perform_later(message)
    message.conversation.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
  end
end
