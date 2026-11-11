require "rails_helper"

RSpec.describe Current do
  after { described_class.reset }

  describe ".user" do
    it "is the signed-in session's user" do
      session = create(:session)
      described_class.session = session
      expect(described_class.user).to eq(session.user)
    end

    it "is nil without a session" do
      described_class.session = nil
      expect(described_class.user).to be_nil
    end
  end
end
