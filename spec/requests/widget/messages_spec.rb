require "rails_helper"

RSpec.describe "Widget messages" do
  include_context "a widget project"

  let!(:article) { create(:article, :published, project: project, title: "Downloading your bill of lading") }

  def ask(question, **options)
    post widget_conversation_messages_path(project.widget_key, token: token, path: "/v2/orders"), params: { message: { body: question } }, **options
  end

  it "answers over Turbo Stream with matching articles" do
    expect { ask("how do I download bill of lading", as: :turbo_stream) }.to change(Message, :count).by(2)

    conversation = project.conversations.find_by!(viewer: "visitor:#{WidgetHelpers::VISITOR}")
    aggregate_failures do
      expect(response.media_type).to eq(Mime[:turbo_stream])
      expect(response.body).to include(%(action="remove" target="resolution_prompt"), %(action="append" target="messages"), %(action="replace" target="message_form"))
      expect(response.body).to include(article.title, "Did that help?")
      expect(conversation.page_url).to eq("/v2/orders")
      expect(project.search_queries.last).to have_attributes(results_count: 1)
    end
  end

  it "answers a returning visitor in the same conversation" do
    ask("bill of lading", as: :turbo_stream)

    expect { ask("download", as: :turbo_stream) }.not_to change(Conversation, :count)
    expect(response).to have_http_status(:ok)
  end

  it "offers a chat with the team when nothing matches" do
    ask("zzzz qqqq", as: :turbo_stream)

    aggregate_failures do
      expect(response.body).to include(CGI.escapeHTML(Widget::SuggestArticles::NOT_FOUND), "chat with the team")
      expect(response.body).not_to include("Did that help?")
    end
  end

  context "with the Support tab switched off" do
    before { project.update!(widget_tabs: %w[home ask articles]) }

    it "doesn't offer a chat when nothing matches" do
      ask("zzzz qqqq", as: :turbo_stream)

      expect(response.body).not_to include("chat with the team")
    end

    it "asks whether an answer helped without offering a chat", :aggregate_failures do
      ask("download", as: :turbo_stream)

      expect(response.body).to include("Did that help?", "Yes, thanks")
      expect(response.body).not_to include("No, chat with the team")
    end
  end

  it "is a 404 when the Ask AI tab is switched off" do
    project.update!(widget_tabs: %w[home articles support])

    expect { ask("download", as: :turbo_stream) }.not_to change(Message, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "redirects to the thread for a plain form post" do
    ask("bill of lading")

    expect(response).to redirect_to(%r{/widget/#{project.widget_key}/conversation\?})
  end

  it "ignores a blank question" do
    expect { ask("   ", as: :turbo_stream) }.not_to change(Message, :count)
    expect(response).to redirect_to(%r{/conversation\?})
  end

  context "with the AI agent on" do
    before { create(:ai_agent, project:) }

    it "saves the question with a pending AI answer, shows the typing dots and queues the answer", :aggregate_failures do
      expect { ask("Where is my booth?", as: :turbo_stream) }.to have_enqueued_job(AiAnswerJob)
        .with(an_instance_of(Message), user_id: nil, roles: [])

      reply = Message.ai.sole
      expect(reply).to be_pending
      expect(response.body).to include(%(id="#{ActionView::RecordIdentifier.dom_id(reply, :body)}"), "Writing an answer")
      expect(project.search_queries).to be_empty
    end

    it "passes the user id and roles only for a verified visitor", :aggregate_failures do
      verified = widget_token(project, user_id: "42", verified: true, roles: [ "exhibitor" ])
      expect { post widget_conversation_messages_path(project.widget_key, token: verified), params: { message: { body: "Hi" } }, as: :turbo_stream }
        .to have_enqueued_job(AiAnswerJob).with(an_instance_of(Message), user_id: "42", roles: [ "exhibitor" ])

      unverified = widget_token(project, visitor_token: "visitor-unverified-0001", user_id: "42", verified: false)
      expect { post widget_conversation_messages_path(project.widget_key, token: unverified), params: { message: { body: "Hi" } }, as: :turbo_stream }
        .to have_enqueued_job(AiAnswerJob).with(an_instance_of(Message), user_id: nil, roles: [])
    end
  end

  it "suggests articles when the AI agent is switched off", :aggregate_failures do
    create(:ai_agent, project:, enabled: false)

    expect { ask("bill of lading", as: :turbo_stream) }.not_to have_enqueued_job(AiAnswerJob)
    expect(Message.last).to be_bot
  end
end
