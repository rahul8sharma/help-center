require "rails_helper"

RSpec.describe "Conversation transcript" do
  let(:project) { create(:project) }

  it "shows the messages, suggested articles and visitor details" do
    article = create(:article, :published, project: project, title: "Bill of lading")
    conversation = create(:conversation, project: project, user_name: "Ada", user_email: "ada@example.com",
      external_user_id: "42", identity_verified: true, page_url: "/v2/orders", resolved_at: 1.hour.ago)
    create(:message, conversation: conversation, body: "How do I get a BOL?")
    create(:message, :bot, conversation: conversation, article_ids: [ article.id ])

    get project_conversation_path(project, conversation)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("How do I get a BOL?", "Bill of lading", "Verified", "ada@example.com", "42", "/v2/orders", "Resolved")
    end
  end

  it "labels AI answers, formatted, and those that fell back to articles", :aggregate_failures do
    conversation = create(:conversation, project: project)
    create(:message, :ai, conversation: conversation, body: "Your booth is **B12**.")
    create(:message, :ai, conversation: conversation, status: :failed, body: Widget::SuggestArticles::NOT_FOUND)

    get project_conversation_path(project, conversation)

    expect(response.body).to include("AI agent", "(fell back to articles)", CGI.escapeHTML(Widget::SuggestArticles::NOT_FOUND))
    assert_select "strong", text: "B12"
  end

  it "handles an anonymous, empty, open conversation" do
    conversation = create(:conversation, project: project)
    get project_conversation_path(project, conversation)

    aggregate_failures do
      expect(response.body).to include("Anonymous visitor", "No messages.", "Open")
      expect(response.body).not_to include("Verified")
    end
  end

  it "is a 404 for another project's conversation" do
    get project_conversation_path(project, create(:conversation))

    expect(response).to have_http_status(:not_found)
  end
end
