require "rails_helper"

RSpec.describe Widget::StartSession do
  let(:project) { create(:project) }
  let(:verifier) { class_double(Widget::VerifyIdentity, call: false) }
  let(:visitor) { SecureRandom.uuid }

  def start(params, verifier: self.verifier) = described_class.call(project:, params:, verifier:)

  it "builds a session from the loader's parameters" do
    allow(verifier).to receive(:call).and_return(true)
    params = ActionController::Parameters.new(visitor:, user_id: "42", name: "Ada", email: "ada@example.com", user_hash: "abc")

    session = start(params)

    aggregate_failures do
      expect(session).to be_a(WidgetSession)
      expect(session).to have_attributes(project_id: project.id, visitor_token: visitor, user_id: "42", name: "Ada",
                                         email: "ada@example.com", verified?: true)
      expect(verifier).to have_received(:call).with(project:, user_id: "42", user_hash: "abc")
    end
  end

  it "builds an anonymous session from empty parameters" do
    session = start({})

    aggregate_failures do
      expect(session.visitor_token).to match(WidgetSession::VISITOR_FORMAT)
      expect(session).to have_attributes(user_id: nil, name: nil, email: nil, verified?: false)
      expect(verifier).to have_received(:call).with(project:, user_id: nil, user_hash: nil)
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

  it "truncates over-long identity fields" do
    session = start({ user_id: "u" * 300, name: "n" * 200, email: "e" * 300 })

    expect([ session.user_id.length, session.name.length, session.email.length ]).to eq([ 255, 120, 255 ])
  end

  it "verifies identity with the real verifier" do
    user_hash = OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, "42")

    aggregate_failures do
      expect(described_class.call(project:, params: { visitor:, user_id: "42", user_hash: })).to be_verified
      expect(described_class.call(project:, params: { visitor:, user_id: "43", user_hash: })).not_to be_verified
    end
  end
end
