require "rails_helper"

RSpec.describe Message do
  subject(:message) { build(:message) }

  it { is_expected.to belong_to(:conversation) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:body) }
    it { is_expected.to validate_length_of(:body).is_at_most(1_000) }

    it do
      expect(message).to define_enum_for(:role)
        .with_values(visitor: "visitor", bot: "bot")
        .backed_by_column_of_type(:string)
        .validating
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
