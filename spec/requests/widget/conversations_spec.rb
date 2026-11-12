require "rails_helper"

RSpec.describe "Widget conversation" do
  include_context "a widget project"

  it "greets a visitor with no conversation yet" do
    get widget_conversation_path(project.widget_key, token: token)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(id="greeting"), %(id="message_form"))
    end
  end

  context "with messages" do
    let(:conversation) { create(:conversation, project: project, visitor_token: WidgetHelpers::VISITOR) }
    let(:article) { create(:article, :published, project: project, title: "Bill of lading") }

    it "shows the thread with the resolution prompt under the last answer" do
      create(:message, conversation: conversation, body: "bol?")
      create(:message, :bot, conversation: conversation, article_ids: [ article.id ])
      get widget_conversation_path(project.widget_key, token: token)

      aggregate_failures do
        expect(response.body).to include("bol?", "Bill of lading", %(id="resolution_prompt"), "No, contact the team")
        expect(response.body).not_to include(%(id="greeting"))
      end
    end

    it "drops the prompt when an earlier answer isn't the last message" do
      create(:message, :bot, conversation: conversation, article_ids: [ article.id ])
      create(:message, conversation: conversation, body: "thanks")
      get widget_conversation_path(project.widget_key, token: token)

      expect(response.body).not_to include("resolution_prompt")
    end

    it "drops the prompt once the conversation is resolved" do
      conversation.update!(resolved_at: Time.current)
      create(:message, :bot, conversation: conversation, article_ids: [ article.id ])
      get widget_conversation_path(project.widget_key, token: token)

      expect(response.body).not_to include("resolution_prompt")
    end

    it "offers the contact form after an answer with no articles" do
      create(:message, :bot, conversation: conversation, body: Widget::AnswerQuestion::NOT_FOUND)
      create(:message, :bot, conversation: conversation, body: Widget::ResolveConversation::REPLY)
      get widget_conversation_path(project.widget_key, token: token)

      expect(response.body.scan(/contact the team/i).size).to eq(1)
    end
  end

  it "is a 404 when the Ask AI tab is switched off" do
    project.update!(widget_tabs: %w[home articles])
    get widget_conversation_path(project.widget_key, token: token)

    expect(response).to have_http_status(:not_found)
  end
end
