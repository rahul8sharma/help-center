require "rails_helper"

RSpec.describe Widget::OpenConversation do
  let(:project) { create(:project) }
  let(:visitor_token) { SecureRandom.uuid }

  def session(visitor: visitor_token, **attributes) = WidgetSession.new(project_id: project.id, visitor_token: visitor, **attributes)

  def open(session, **options) = described_class.call(project:, session:, **options)

  it "starts a conversation for an anonymous visitor, as their browser's" do
    conversation = open(session)

    aggregate_failures do
      expect(conversation).to be_persisted
      expect(conversation).to have_attributes(project:, viewer: "visitor:#{visitor_token}", external_user_id: nil, identity_verified: false,
                                              user_name: nil, user_email: nil, page_url: nil)
    end
  end

  it "keeps a verified user's conversation as theirs, with their identity and current page" do
    conversation = open(session(user_id: "42", name: "Ada", email: "ada@example.com", verified: true), page_url: "https://portal.example.com/v2/orders")

    expect(conversation.reload).to have_attributes(viewer: "user:42", external_user_id: "42", identity_verified: true, user_name: "Ada",
                                                   user_email: "ada@example.com", page_url: "https://portal.example.com/v2/orders")
  end

  it "gives a verified user the same conversation on any browser, and nobody else on theirs", :aggregate_failures do
    ada = open(session(user_id: "42", verified: true))

    expect(open(session(visitor: SecureRandom.uuid, user_id: "42", verified: true))).to eq(ada)
    expect(open(session(user_id: "43", verified: true))).not_to eq(ada)
    expect(open(session)).not_to eq(ada)
    expect(open(session(user_id: "42"))).not_to eq(ada)
  end

  it "records an unverified claim on the browser's conversation, never as verified" do
    conversation = open(session(user_id: "42", name: "Mallory"))

    expect(conversation.reload).to have_attributes(viewer: "visitor:#{visitor_token}", external_user_id: "42", identity_verified: false)
  end

  it "truncates a long page url" do
    expect(open(session, page_url: "/#{'a' * 2_100}").page_url.length).to eq(2_000)
  end

  it "resumes the existing conversation without wiping what it knows" do
    existing = create(:conversation, project:, viewer: "visitor:#{visitor_token}", user_name: "Ada", page_url: "/v2/shop")

    aggregate_failures do
      expect { open(session(email: "ada@example.com")) }.not_to change(Conversation, :count)
      expect(existing.reload).to have_attributes(user_name: "Ada", user_email: "ada@example.com", page_url: "/v2/shop")
    end
  end

  it "keeps the same viewer apart across projects" do
    other = create(:conversation, viewer: "visitor:#{visitor_token}")

    expect(open(session)).not_to eq(other)
  end
end
