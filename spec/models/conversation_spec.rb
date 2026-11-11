require "rails_helper"

RSpec.describe Conversation do
  subject(:conversation) { build(:conversation) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:messages).dependent(:delete_all) }
    it { is_expected.to have_many(:contact_requests).dependent(:nullify) }

    it "orders messages by creation time, then id" do
      conversation.save!
      later = create(:message, conversation:, created_at: 1.minute.from_now)
      earlier = 1.minute.ago
      first, second = Array.new(2) { create(:message, conversation:, created_at: earlier) }
      expect(conversation.messages.reload).to eq([ first, second, later ])
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:visitor_token) }
    it { is_expected.to validate_uniqueness_of(:visitor_token).scoped_to(:project_id) }
  end

  describe "#resolved?" do
    it "is false while resolved_at is blank" do
      expect(conversation).not_to be_resolved
    end

    it "is true once resolved_at is set" do
      conversation.resolved_at = Time.current
      expect(conversation).to be_resolved
    end
  end

  describe "#display_name" do
    it "prefers the user's name" do
      conversation.assign_attributes(user_name: "Ada", user_email: "ada@example.com")
      expect(conversation.display_name).to eq("Ada")
    end

    it "falls back to the user's email when the name is blank" do
      conversation.assign_attributes(user_name: "", user_email: "ada@example.com")
      expect(conversation.display_name).to eq("ada@example.com")
    end

    it "falls back to an anonymous label when both are blank" do
      conversation.assign_attributes(user_name: nil, user_email: "")
      expect(conversation.display_name).to eq("Anonymous visitor")
    end
  end
end
