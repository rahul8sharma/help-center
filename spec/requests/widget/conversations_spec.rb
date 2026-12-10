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

  it "shows the project's logo as the bot's avatar, else the Ask AI icon", :aggregate_failures do
    get widget_conversation_path(project.widget_key, token: token)
    assert_select "#greeting img", count: 0
    assert_select "#greeting span.bg-brand svg"

    project.update!(logo: Rack::Test::UploadedFile.new(StringIO.new("<svg/>"), "image/svg+xml", original_filename: "logo.svg"))
    get widget_conversation_path(project.widget_key, token: token)
    assert_select "#greeting img[src$='/logo.svg']:not([src*='token'])"
  end

  context "with messages" do
    let(:conversation) { create(:conversation, project: project, viewer: "visitor:#{WidgetHelpers::VISITOR}") }
    let(:article) { create(:article, :published, project: project, title: "Bill of lading") }

    it "shows the thread with the resolution prompt under the last answer" do
      create(:message, conversation: conversation, body: "bol?")
      create(:message, :bot, conversation: conversation, article_ids: [ article.id ])
      get widget_conversation_path(project.widget_key, token: token)

      aggregate_failures do
        expect(response.body).to include("bol?", "Bill of lading", %(id="resolution_prompt"), "No, chat with the team")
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

    it "offers a chat with the team after an answer with no articles" do
      create(:message, :bot, conversation: conversation, body: Widget::SuggestArticles::NOT_FOUND)
      create(:message, :bot, conversation: conversation, body: Widget::ResolveConversation::REPLY)
      get widget_conversation_path(project.widget_key, token: token)

      expect(response.body.scan(/chat with the team/i).size).to eq(1)
    end
  end

  context "with the AI agent on" do
    let!(:agent) { create(:ai_agent, project:, name: "OneView AI") }
    let(:conversation) { create(:conversation, project:, viewer: "visitor:#{WidgetHelpers::VISITOR}") }
    let(:article) { create(:article, :published, project:, title: "Bill of lading") }

    def visit_thread = get(widget_conversation_path(project.widget_key, token: token))

    it "greets in the agent's name and listens for answers, before any conversation", :aggregate_failures do
      visit_thread

      expect(response.body).to include("Hi! I'm OneView AI, an AI agent.")
      assert_select "turbo-cable-stream-source.hidden"
      assert_select "meta[name=turbo-refresh-method][content=morph]"
    end

    it "shows an answer being written, then one that stalled", :aggregate_failures do
      create(:message, conversation:, body: "Where is my booth?")
      create(:message, :pending, conversation:)
      visit_thread
      expect(response.body).to include("Writing an answer")

      Message.ai.sole.update!(created_at: 1.hour.ago)
      visit_thread
      expect(response.body).to include("Sorry, I couldn't answer that just now.", "chat with the team")
    end

    it "shows a finished answer formatted, with related articles and the prompt only on the last", :aggregate_failures do
      create(:message, conversation:, body: "Where is my booth?")
      first = create(:message, :ai, conversation:, body: "It's **B12**.", article_ids: [ article.id ])
      visit_thread
      assert_select "##{ActionView::RecordIdentifier.dom_id(first)}" do
        assert_select "strong", text: "B12"
        assert_select "a", text: "Bill of lading"
        assert_select "#resolution_prompt"
      end

      create(:message, conversation:, body: "Thanks")
      create(:message, :ai, conversation:, body: "You're welcome!")
      visit_thread
      assert_select "#resolution_prompt", count: 1
      assert_select "##{ActionView::RecordIdentifier.dom_id(first)} #resolution_prompt", count: 0
    end

    it "drops the prompt once resolved, and the team links when Support is off", :aggregate_failures do
      project.update!(widget_tabs: %w[home ask])
      create(:message, :ai, conversation:)
      create(:message, :pending, conversation:, created_at: 1.hour.ago)
      visit_thread
      expect(response.body).not_to include("chat with the team")

      conversation.update!(resolved_at: Time.current)
      Message.where(status: :pending).delete_all
      visit_thread
      expect(response.body).not_to include("resolution_prompt")
    end

    it "shows a failed answer as the article suggestions it fell back to" do
      create(:message, :ai, conversation:, status: :failed, body: Widget::SuggestArticles::FOUND, article_ids: [ article.id ])
      visit_thread

      assert_select "li[data-role=ai]", text: /Here are some articles/
    end

    it "names the agent generically if it's gone" do
      create(:message, :ai, conversation:)
      agent.destroy!
      visit_thread

      expect(response.body).to include("AI agent · AI")
    end
  end

  describe "whose thread it is" do
    let(:ada) { widget_token(project, user_id: "42", verified: true) }
    let!(:agent) { create(:ai_agent, project:) }

    before do
      conversation = create(:conversation, project:, viewer: "user:42", external_user_id: "42", identity_verified: true)
      create(:message, conversation:, body: "Where is my booth?")
      create(:message, :ai, conversation:, body: "Your booth is B12.")
    end

    def thread_for(token)
      get widget_conversation_path(project.widget_key, token:)
      response.body
    end

    it "shows a verified user their own answers" do
      expect(thread_for(ada)).to include("Your booth is B12.")
    end

    it "never shows them to the next user, an anonymous visitor or an unverified claim on the same browser", :aggregate_failures do
      expect(thread_for(widget_token(project, user_id: "43", verified: true))).not_to include("B12")
      expect(thread_for(token)).not_to include("B12")
      expect(thread_for(widget_token(project, user_id: "42", verified: false))).not_to include("B12")
    end

    it "never shows them to a page opened with just the browser's visitor id" do
      get widget_conversation_path(project.widget_key, visitor: WidgetHelpers::VISITOR, user_id: "42", user_hash: "forged")

      expect(response.body).not_to include("B12")
    end

    it "listens for answers on the viewer's own stream" do
      thread_for(ada)
      signed = css_select("turbo-cable-stream-source").first["signed-stream-name"]

      expect(Turbo::StreamsChannel.verified_stream_name(signed)).to eq([ project.to_gid_param, "ai_answers", "user:42" ].join(":"))
    end

    it "starts the next user's question afresh, without the first user's history", :aggregate_failures do
      post widget_conversation_messages_path(project.widget_key, token: widget_token(project, user_id: "43", verified: true)),
           params: { message: { body: "And mine?" } }, as: :turbo_stream

      theirs = project.conversations.find_by!(viewer: "user:43")
      expect(theirs.messages.map(&:body)).to eq([ "And mine?", "" ])
      expect(project.conversations.find_by!(viewer: "user:42").messages.count).to eq(2)
    end
  end

  it "is a 404 when the Ask AI tab is switched off" do
    project.update!(widget_tabs: %w[home articles])
    get widget_conversation_path(project.widget_key, token: token)

    expect(response).to have_http_status(:not_found)
  end
end
