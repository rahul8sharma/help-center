require "rails_helper"

RSpec.describe "Widget resolution" do
  include_context "a widget project"

  let!(:conversation) { create(:conversation, project: project, viewer: "visitor:#{WidgetHelpers::VISITOR}") }

  it "resolves the conversation and replies over Turbo Stream" do
    post widget_conversation_resolution_path(project.widget_key, token: token), as: :turbo_stream

    aggregate_failures do
      expect(conversation.reload).to be_resolved
      expect(response.body).to include(%(action="remove" target="resolution_prompt"), "glad that helped")
    end
  end

  it "redirects to the thread for a plain form post" do
    post widget_conversation_resolution_path(project.widget_key, token: token)

    expect(response).to redirect_to(%r{/conversation\?})
  end

  it "is a 404 without a conversation" do
    post widget_conversation_resolution_path(project.widget_key, token: widget_token(project, visitor_token: "someone-else-1234567"))

    expect(response).to have_http_status(:not_found)
  end

  it "is a 404 when the Ask AI tab is switched off" do
    project.update!(widget_tabs: %w[home support])
    post widget_conversation_resolution_path(project.widget_key, token: token)

    expect(response).to have_http_status(:not_found)
  end
end
