require "rails_helper"

RSpec.describe Widget::StartSession do
  let(:project) { create(:project) }
  let(:verifier) { class_double(Widget::VerifyIdentity, call: false) }
  let(:visitor) { SecureRandom.uuid }

  def start(params, verifier: self.verifier) = described_class.call(project:, params:, verifier:)

  it "builds a session from the loader's parameters" do
    allow(verifier).to receive(:call).and_return(true)
    params = ActionController::Parameters.new(visitor:, user_id: "42", name: "Ada", email: "ada@example.com", user_hash: "abc",
                                              roles: "exhibitor")

    session = start(params)

    aggregate_failures do
      expect(session).to be_a(WidgetSession)
      expect(session).to have_attributes(project_id: project.id, visitor_token: visitor, user_id: "42", name: "Ada",
                                         email: "ada@example.com", verified?: true, roles: [ "exhibitor" ])
      expect(verifier).to have_received(:call).with(project:, user_id: "42", user_hash: "abc", roles: [ "exhibitor" ])
    end
  end

  it "builds an anonymous session from empty parameters" do
    session = start({})

    aggregate_failures do
      expect(session.visitor_token).to match(WidgetSession::VISITOR_FORMAT)
      expect(session).to have_attributes(user_id: nil, name: nil, email: nil, verified?: false, roles: [])
      expect(verifier).to have_received(:call).with(project:, user_id: nil, user_hash: nil, roles: [])
    end
  end

  [ "short", "has spaces in it, sixteen+", "<script>alert(1)</script>", "a" * 65 ].each do |bad|
    it "replaces a malformed visitor token (#{bad.first(20).inspect})" do
      token = start({ visitor: bad }).visitor_token

      aggregate_failures do
        expect(token).not_to eq(bad)
        expect(token).to match(WidgetSession::VISITOR_FORMAT)
      end
    end
  end

  it "truncates an over-long name and email" do
    session = start({ user_id: "u" * 255, name: "n" * 200, email: "e" * 300 })

    expect([ session.user_id.length, session.name.length, session.email.length ]).to eq([ 255, 120, 255 ])
  end

  it "ignores, never shortens, an over-long user id, so the id kept is always the one signed", :aggregate_failures do
    allow(verifier).to receive(:call).and_return(false)
    session = start({ user_id: "u" * 256, user_hash: "abc" })

    expect(session.user_id).to be_nil
    expect(verifier).to have_received(:call).with(hash_including(user_id: nil))
  end

  describe "the roles parameter" do
    before { allow(verifier).to receive(:call).and_return(true) }

    it "normalizes the comma-separated role keys" do
      session = start({ user_id: "42", user_hash: "abc", roles: " Exhibitor ,buyer,,exhibitor, " })

      aggregate_failures do
        expect(session.roles).to eq([ "buyer", "exhibitor" ])
        expect(verifier).to have_received(:call).with(hash_including(roles: [ "buyer", "exhibitor" ]))
      end
    end

    it "keeps at most 20 role keys" do
      keys = (1..25).map { |n| format("role%02d", n) }

      expect(start({ roles: keys.join(",") }).roles).to eq(keys.first(20))
    end

    it "ignores whatever follows the first 1,000 characters" do
      keys = start({ roles: "#{'a' * 998},bcd" }).roles

      expect(keys).to eq([ "a" * 998, "b" ])
    end

    it "drops the roles of a visitor who isn't verified" do
      allow(verifier).to receive(:call).and_return(false)

      aggregate_failures do
        expect(start({ user_id: "42", user_hash: "abc", roles: "exhibitor" }).roles).to eq([])
        expect(verifier).to have_received(:call).with(hash_including(roles: [ "exhibitor" ]))
      end
    end
  end

  describe "with verified identity required" do
    let(:project) { create(:project, require_verified_identity: true) }
    let(:params) { { visitor:, user_id: "42", name: "Ada", email: "ada@example.com", user_hash: "abc", roles: "exhibitor" } }

    it "keeps a verified visitor's identity and roles" do
      allow(verifier).to receive(:call).and_return(true)

      expect(start(params)).to have_attributes(user_id: "42", name: "Ada", email: "ada@example.com", verified?: true, roles: [ "exhibitor" ])
    end

    it "makes an unverified visitor anonymous", :aggregate_failures do
      session = start(params)

      expect(session).to have_attributes(visitor_token: visitor, user_id: nil, name: nil, email: nil, verified?: false, roles: [])
      expect(verifier).to have_received(:call).with(project:, user_id: "42", user_hash: "abc", roles: [ "exhibitor" ])
    end

    it "uses the real verifier", :aggregate_failures do
      user_hash = Widget::VerifyIdentity.user_hash(project:, user_id: "42")
      verified = described_class.call(project:, params: { visitor:, user_id: "42", name: "Ada", user_hash: })
      forged = described_class.call(project:, params: { visitor:, user_id: "43", name: "Eve", user_hash: })

      expect(verified).to have_attributes(user_id: "42", name: "Ada", verified?: true)
      expect(forged).to have_attributes(user_id: nil, name: nil, verified?: false)
    end
  end

  it "keeps an unverified visitor's claims when verified identity isn't required" do
    session = start({ visitor:, user_id: "42", name: "Ada", email: "ada@example.com", user_hash: "abc" })

    expect(session).to have_attributes(user_id: "42", name: "Ada", email: "ada@example.com", verified?: false)
  end

  it "verifies identity with the real verifier" do
    user_hash = OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42")

    aggregate_failures do
      expect(described_class.call(project:, params: { visitor:, user_id: "42", user_hash: })).to be_verified
      expect(described_class.call(project:, params: { visitor:, user_id: "43", user_hash: })).not_to be_verified
    end
  end

  it "verifies role keys with the real verifier" do
    user_hash = Widget::VerifyIdentity.user_hash(project:, user_id: "42", roles: [ "exhibitor" ])
    with_roles = described_class.call(project:, params: { visitor:, user_id: "42", user_hash:, roles: "Exhibitor" })
    claimed = described_class.call(project:, params: { visitor:, user_id: "42", user_hash:, roles: "exhibitor,admin" })

    aggregate_failures do
      expect(with_roles).to have_attributes(verified?: true, roles: [ "exhibitor" ])
      expect(claimed).to have_attributes(verified?: false, roles: [])
    end
  end
end
