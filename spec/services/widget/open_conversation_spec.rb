require "rails_helper"

RSpec.describe Widget::OpenConversation do
  let(:project) { create(:project) }
  let(:visitor_token) { SecureRandom.uuid }

  def session(**attributes) = WidgetSession.new(project_id: project.id, visitor_token:, **attributes)

  it "starts a conversation for an anonymous visitor" do
    conversation = described_class.call(project:, session: session)

    aggregate_failures do
      expect(conversation).to be_persisted
      expect(conversation).to have_attributes(project:, visitor_token:, external_user_id: nil, identity_verified: false,
                                              user_name: nil, user_email: nil, page_url: nil)
    end
  end

  it "stores the visitor's identity and current page" do
    conversation = described_class.call(
      project:, page_url: "https://portal.example.com/v2/orders",
      session: session(user_id: "42", name: "Ada", email: "ada@example.com", verified: true)
    )

    expect(conversation.reload).to have_attributes(external_user_id: "42", identity_verified: true, user_name: "Ada",
                                                   user_email: "ada@example.com", page_url: "https://portal.example.com/v2/orders")
  end

  it "truncates a long page url" do
    conversation = described_class.call(project:, session: session, page_url: "/#{'a' * 2_100}")

    expect(conversation.page_url.length).to eq(2_000)
  end

  it "resumes the visitor's existing conversation without wiping what it knows" do
    existing = create(:conversation, project:, visitor_token:, user_name: "Ada", page_url: "/v2/shop")

    aggregate_failures do
      expect { described_class.call(project:, session: session(email: "ada@example.com")) }.not_to change(Conversation, :count)
      expect(existing.reload).to have_attributes(user_name: "Ada", user_email: "ada@example.com", page_url: "/v2/shop")
    end
  end

  it "drops a verified flag the new session no longer carries" do
    create(:conversation, project:, visitor_token:, external_user_id: "42", identity_verified: true)

    conversation = described_class.call(project:, session: session(user_id: "43"))

    expect(conversation.reload).to have_attributes(external_user_id: "43", identity_verified: false)
  end

  it "keeps a verified identity when the visitor returns without one" do
    create(:conversation, project:, visitor_token:, external_user_id: "42", identity_verified: true)

    conversation = described_class.call(project:, session: session)

    expect(conversation.reload).to have_attributes(external_user_id: "42", identity_verified: true)
  end

  it "keeps the same visitor token apart across projects" do
    other = create(:conversation, visitor_token:)

    expect(described_class.call(project:, session: session)).not_to eq(other)
  end
end
