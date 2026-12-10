require "rails_helper"

RSpec.describe "Inbox chat tickets" do
  let(:project) { create(:project, name: "OneView") }
  let!(:rahul) { create(:teammate, name: "Rahul Sharma", email: Actor.staff.email) }
  let(:chat) { create(:chat, :closed, project: project, name: "Jane Doe") }
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }
  let(:valid) { { work_item_type: "bug", title: "Badge PDF fails", description: "Error on download.", priority: "1", tags_text: "badges, pdf", ai_drafted: "true" } }

  before { create(:chat_message, chat: chat, body: "My badge won't download.") }

  describe "the draft" do
    let(:reply) { { work_item_type: "Bug", title: "Badge PDF fails to download", description: "The customer can't download.", priority: 2, tags: [ "badges" ] } }

    it "is drafted by the project's AI model", :aggregate_failures do
      server = FakeHttpServer.start do
        [ 200, { "Content-Type" => "application/json" }, { choices: [ { message: { content: reply.to_json } } ] }.to_json ]
      end
      create(:ai_agent, project: project, endpoint_url: "#{server.url}/v1")

      get new_inbox_chat_ticket_path(chat)

      expect(response).to have_http_status(:ok)
      assert_select "turbo-frame##{ActionView::RecordIdentifier.dom_id(chat, :ticket_form)} form[action='#{inbox_chat_tickets_path(chat)}']"
      assert_select "select[name='ticket[work_item_type]'] option[selected][value=bug]"
      assert_select "input[name='ticket[title]'][value='Badge PDF fails to download']"
      assert_select "textarea[name='ticket[description]']", text: "The customer can't download."
      assert_select "input[name='ticket[tags_text]'][value=badges]"
      assert_select "input[type=hidden][name='ticket[ai_drafted]'][value=true]"
      expect(response.body).to include("Drafted by AI from the chat")
      expect(server.requests.pop.json["messages"].last["content"]).to include("Customer: My badge won't download.")
    ensure
      server&.stop
    end

    it "is prefilled from the chat when the model is offline", :aggregate_failures do
      create(:ai_agent, project: project, endpoint_url: "http://127.0.0.1:9/v1")

      get new_inbox_chat_ticket_path(chat)

      expect(response.body).to include("The AI model couldn't draft it")
      assert_select "input[name='ticket[title]'][value=?]", "My badge won't download."
    end
  end

  describe "creating one" do
    it "saves it on the chat, notes it in the thread and logs it", :aggregate_failures do
      post inbox_chat_tickets_path(chat), params: { ticket: valid }, headers: turbo_stream

      ticket = chat.tickets.sole
      expect(ticket).to have_attributes(project: project, teammate: rahul, work_item_type: "bug", title: "Badge PDF fails",
                                        priority: 1, tags: %w[badges pdf], ai_drafted: true)
      expect(chat.messages.by_event.last.body).to eq("Rahul Sharma created Bug ticket ##{ticket.id}: Badge PDF fails")
      expect(project.audit_events.find_by!(auditable_type: "Ticket")).to have_attributes(action: "created", actor_name: Actor.staff.name)
      expect(flash[:notice]).to eq("Ticket ##{ticket.id} created and attached to the chat.")
    end

    it "closes the popup by removing it, then refreshes the page", :aggregate_failures do
      post inbox_chat_tickets_path(chat), params: { ticket: valid }, headers: turbo_stream

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      assert_select "turbo-stream[action=remove][target=#{ActionView::RecordIdentifier.dom_id(chat, :ticket_dialog)}]"
      assert_select "turbo-stream[action=refresh]:not([request-id])"
    end

    it "goes back to the chat without Turbo" do
      post inbox_chat_tickets_path(chat), params: { ticket: valid }

      expect(response).to redirect_to(inbox_chat_path(chat))
    end

    it "shows what's wrong in the popup", :aggregate_failures do
      post inbox_chat_tickets_path(chat), params: { ticket: valid.merge(title: " ", work_item_type: "epic") }, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "turbo-frame##{ActionView::RecordIdentifier.dom_id(chat, :ticket_form)} [role=alert]", text: /Title can't be blank/
      expect(chat.tickets.reload).to be_empty
      expect(chat.messages.by_event).to be_empty
    end
  end

  describe "on the chat page" do
    let(:dialog_id) { ActionView::RecordIdentifier.dom_id(chat, :ticket_dialog) }

    it "offers a ticket once the chat is closed, in the header and under the thread", :aggregate_failures do
      get inbox_chat_path(chat)

      expect(response.body).to include("Does engineering need to follow up?")
      assert_select "#chat header button[commandfor=#{dialog_id}][command=show-modal]", text: "Create ticket"
      assert_select "button[commandfor=#{dialog_id}][command=show-modal]", text: /Create ticket/, count: 2
      assert_select "dialog##{dialog_id}[data-turbo-permanent] turbo-frame[loading=lazy][src='#{new_inbox_chat_ticket_path(chat)}']", count: 1
      assert_select "aside h3", text: "Tickets", count: 0
    end

    it "offers a ticket during the chat too, from the header", :aggregate_failures do
      chat.update!(status: :open, closed_at: nil, closed_by: nil)

      get inbox_chat_path(chat)

      assert_select "#chat header button[commandfor=#{dialog_id}][command=show-modal]", text: "Create ticket"
      assert_select "dialog##{dialog_id} turbo-frame[loading=lazy][src='#{new_inbox_chat_ticket_path(chat)}']"
      expect(response.body).not_to include("Does engineering need to follow up?")
    end

    it "shows the chat's tickets in the thread and the details", :aggregate_failures do
      ticket = create(:ticket, chat: chat, teammate: rahul, work_item_type: "user_story", title: "Export badges", tags: [ "badges" ], ai_drafted: true)

      get inbox_chat_path(chat)

      expect(response.body).to include("1 ticket from this chat")
      assert_select "button[command=show-modal]", text: "Create another ticket"
      link = "a[href='#{inbox_chat_ticket_path(chat, ticket)}'][target=_blank][rel=noopener]"
      assert_select "#chat #{link}", count: 2
      assert_select link, text: /User Story.*Export badges.*P2 · High · Rahul Sharma/m
      assert_select "aside #{link}"
    end

    it "keeps showing the tickets while the chat is open", :aggregate_failures do
      chat.update!(status: :open, closed_at: nil, closed_by: nil)
      ticket = create(:ticket, chat: chat, teammate: nil, title: "Export badges")

      get inbox_chat_path(chat)

      expect(response.body).not_to include("ticket from this chat")
      assert_select "button[command=show-modal]", text: "Create ticket", count: 1
      assert_select "aside a[href='#{inbox_chat_ticket_path(chat, ticket)}']", text: /Former teammate/
    end

    it "lets a teammate who doesn't have the chat create one" do
      chat.update!(status: :open, closed_at: nil, closed_by: nil, assignee: create(:teammate, name: "Ananya Iyer"))

      post inbox_chat_tickets_path(chat), params: { ticket: valid }

      expect(chat.tickets.sole.teammate).to eq(rahul)
    end
  end

  describe "its own page" do
    it "shows the ticket and the chat it came from", :aggregate_failures do
      chat.update!(identity_verified: true, external_user_id: "16")
      create(:chat_message, :by_teammate, chat: chat, teammate: rahul, body: "Which browser?")
      ticket = create(:ticket, chat: chat, teammate: rahul, work_item_type: "bug", title: "Badge PDF fails", priority: 1,
                               description: "Steps:\n1. Open Badges", tags: %w[badges pdf], ai_drafted: true)

      get inbox_chat_ticket_path(chat, ticket)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /##{ticket.id} Badge PDF fails/
      assert_select "h1", text: "Badge PDF fails"
      assert_select "header", text: /Bug.*Ticket ##{ticket.id}.*Drafted by AI/m
      assert_select "section p.whitespace-pre-line", text: "Steps: 1. Open Badges"
      expect(response.body).to include("Steps:\n1. Open Badges")
      assert_select "[aria-label=Tags] .chip", count: 2
      assert_select "aside", text: /1 · Critical.*Rahul Sharma.*Not sent yet.*Jane Doe · Verified.*jane@example\.com.*OneView.*Closed/m
      assert_select "ol[aria-label=Messages] li", text: /My badge won't download|Which browser\?/, count: 2
      assert_select "a[href='#{inbox_chat_path(chat)}']", text: "Open the chat"
    end

    it "shows a plain ticket from an unverified visitor without an email", :aggregate_failures do
      chat = create(:chat, :verified, project: project, email: nil)
      ticket = create(:ticket, chat: chat, teammate: nil, tags: [], ai_drafted: false)

      get inbox_chat_ticket_path(chat, ticket)

      assert_select "header", text: /Drafted by AI/, count: 0
      assert_select "[aria-label=Tags]", count: 0
      assert_select "aside", text: /Former teammate/
      assert_select "aside a[href^='mailto:']", count: 0
    end

    it "is only found through its own chat" do
      ticket = create(:ticket)

      get inbox_chat_ticket_path(chat, ticket)

      expect(response).to have_http_status(:not_found)
    end
  end
end
