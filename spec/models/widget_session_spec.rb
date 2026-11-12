require "rails_helper"

RSpec.describe WidgetSession do
  subject(:widget_session) do
    described_class.new(project_id: project.id, visitor_token: visitor_token, user_id: "u-42",
                        name: "Ada", email: "ada@example.com", verified: true)
  end

  let(:project) { create(:project) }
  let(:visitor_token) { SecureRandom.uuid }

  def sign(payload) = described_class.verifier.generate(payload, purpose: described_class::PURPOSE)

  describe "#initialize" do
    it "keeps the given details", :aggregate_failures do
      expect(widget_session).to have_attributes(project_id: project.id, visitor_token: visitor_token,
                                                user_id: "u-42", name: "Ada", email: "ada@example.com")
      expect(widget_session).to be_verified
    end

    it "turns blank user details into nil and defaults to unverified, with no roles", :aggregate_failures do
      anonymous = described_class.new(project_id: project.id, visitor_token: visitor_token, user_id: "", name: " ", email: "")
      expect(anonymous).to have_attributes(user_id: nil, name: nil, email: nil, roles: [])
      expect(anonymous).not_to be_verified
    end

    it "keeps the role keys of a verified visitor" do
      verified = described_class.new(project_id: project.id, visitor_token: visitor_token, verified: true, roles: [ "exhibitor" ])

      expect(verified.roles).to eq([ "exhibitor" ])
    end

    it "treats nil roles of a verified visitor as none" do
      verified = described_class.new(project_id: project.id, visitor_token: visitor_token, verified: true, roles: nil)

      expect(verified.roles).to eq([])
    end

    it "drops the role keys of an unverified visitor" do
      unverified = described_class.new(project_id: project.id, visitor_token: visitor_token, roles: [ "exhibitor" ])

      expect(unverified.roles).to eq([])
    end
  end

  describe "#viewer_key" do
    it "is the user for a verified visitor, so it's the same on every device" do
      expect(widget_session.viewer_key).to eq("user:u-42")
    end

    it "is the browser's visitor token for an unverified visitor, even one who names a user", :aggregate_failures do
      expect(described_class.new(project_id: project.id, visitor_token: visitor_token, user_id: "u-42").viewer_key)
        .to eq("visitor:#{visitor_token}")
      expect(described_class.new(project_id: project.id, visitor_token: visitor_token).viewer_key).to eq("visitor:#{visitor_token}")
    end
  end

  describe ".from_token" do
    it "round-trips a session through its token", :aggregate_failures do
      restored = described_class.from_token(widget_session.to_token, project:)
      expect(restored).to have_attributes(project_id: project.id, visitor_token: visitor_token,
                                          user_id: "u-42", name: "Ada", email: "ada@example.com")
      expect(restored).to be_verified
    end

    it "round-trips a verified visitor's role keys" do
      with_roles = described_class.new(project_id: project.id, visitor_token: visitor_token, user_id: "u-42",
                                        verified: true, roles: [ "buyer", "exhibitor" ])

      expect(described_class.from_token(with_roles.to_token, project:).roles).to eq([ "buyer", "exhibitor" ])
    end

    it "round-trips an anonymous, unverified session", :aggregate_failures do
      anonymous = described_class.new(project_id: project.id, visitor_token: visitor_token)
      restored = described_class.from_token(anonymous.to_token, project:)
      expect(restored).to have_attributes(visitor_token: visitor_token, user_id: nil, name: nil, email: nil)
      expect(restored).not_to be_verified
    end

    it "rejects a token for another project" do
      expect(described_class.from_token(widget_session.to_token, project: create(:project))).to be_nil
    end

    it "rejects a tampered token" do
      expect(described_class.from_token("#{widget_session.to_token}x", project:)).to be_nil
    end

    it "rejects a token signed for another purpose" do
      token = described_class.verifier.generate({ "project_id" => project.id, "visitor_token" => visitor_token }, purpose: "other")
      expect(described_class.from_token(token, project:)).to be_nil
    end

    [ nil, "", "garbage" ].each do |token|
      it "rejects #{token.inspect}" do
        expect(described_class.from_token(token, project:)).to be_nil
      end
    end

    it "rejects a signed payload that isn't a hash" do
      expect(described_class.from_token(sign([ project.id ]), project:)).to be_nil
    end

    it "rejects a signed hash that is missing required fields" do
      expect(described_class.from_token(sign({ "project_id" => project.id }), project:)).to be_nil
    end

    it "rejects a signed hash with unknown fields" do
      payload = { "project_id" => project.id, "visitor_token" => visitor_token, "admin" => true }
      expect(described_class.from_token(sign(payload), project:)).to be_nil
    end
  end
end
