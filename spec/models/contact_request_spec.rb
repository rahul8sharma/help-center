require "rails_helper"

RSpec.describe ContactRequest do
  subject(:contact_request) { build(:contact_request) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to belong_to(:conversation).optional }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(120) }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:message) }
    it { is_expected.to validate_length_of(:message).is_at_most(5_000) }
    it { is_expected.to allow_value("ada@example.com").for(:email) }
    it { is_expected.not_to allow_value("ada at example").for(:email) }
  end

  it "strips and downcases the email" do
    contact_request.email = "  Ada@Example.COM "
    expect(contact_request.email).to eq("ada@example.com")
  end

  describe ".recent" do
    it "returns the newest requests first" do
      older = create(:contact_request, created_at: 2.days.ago)
      newer = create(:contact_request, created_at: 1.hour.ago)
      expect(described_class.recent).to eq([ newer, older ])
    end
  end
end
