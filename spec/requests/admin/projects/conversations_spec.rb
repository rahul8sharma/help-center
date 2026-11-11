require "rails_helper"

RSpec.describe "Admin conversation transcript" do
  include_context "signed in as an editor"

  let(:project) { create(:project) }

  it "shows the messages, suggested articles and visitor details" do
    article = create(:article, :published, project: project, title: "Bill of lading")
    conversation = create(:conversation, project: project, user_name: "Ada", user_email: "ada@example.com",
      external_user_id: "42", identity_verified: true, page_url: "/v2/orders", resolved_at: 1.hour.ago)
    create(:message, conversation: conversation, body: "How do I get a BOL?")
    create(:message, :bot, conversation: conversation, article_ids: [ article.id ])

    get admin_project_conversation_path(project, conversation)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("How do I get a BOL?", "Bill of lading", "Verified", "ada@example.com", "42", "/v2/orders", "Resolved")
    end
  end

  it "handles an anonymous, empty, open conversation" do
    conversation = create(:conversation, project: project)
    get admin_project_conversation_path(project, conversation)

    aggregate_failures do
      expect(response.body).to include("Anonymous visitor", "No messages.", "Open")
      expect(response.body).not_to include("Verified")
    end
  end

  it "is a 404 for another project's conversation" do
    get admin_project_conversation_path(project, create(:conversation))

    expect(response).to have_http_status(:not_found)
  end
end
