require "rails_helper"

RSpec.describe "Widget messages" do
  include_context "a widget project"

  let!(:article) { create(:article, :published, project: project, title: "Downloading your bill of lading") }

  def ask(question, **options)
    post widget_conversation_messages_path(project.widget_key, token: token, path: "/v2/orders"), params: { message: { body: question } }, **options
  end

  it "answers over Turbo Stream with matching articles" do
    expect { ask("how do I download bill of lading", as: :turbo_stream) }.to change(Message, :count).by(2)

    conversation = project.conversations.find_by!(visitor_token: WidgetHelpers::VISITOR)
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

  it "offers to contact the team when nothing matches" do
    ask("zzzz qqqq", as: :turbo_stream)

    aggregate_failures do
      expect(response.body).to include(CGI.escapeHTML(Widget::AnswerQuestion::NOT_FOUND), "contact the team")
      expect(response.body).not_to include("Did that help?")
    end
  end

  context "with the Support tab switched off" do
    before { project.update!(widget_tabs: %w[home ask articles]) }

    it "doesn't offer the contact form when nothing matches" do
      ask("zzzz qqqq", as: :turbo_stream)

      expect(response.body).not_to include("contact the team")
    end

    it "asks whether an answer helped without offering the contact form", :aggregate_failures do
      ask("download", as: :turbo_stream)

      expect(response.body).to include("Did that help?", "Yes, thanks")
      expect(response.body).not_to include("No, contact the team")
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
end
