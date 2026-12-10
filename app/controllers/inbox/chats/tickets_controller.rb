module Inbox
  module Chats
    # A chat's tickets. `new` drafts one with the AI model for the "Create ticket" popup (whose form loads it
    # into a lazy Turbo frame when it first opens), `create` saves it on the chat, and `show` is its own page,
    # which the chat opens in a new tab.
    class TicketsController < BaseController
      def show
        @ticket = @chat.tickets.includes(:teammate).find(params[:id])
        @messages = @chat.messages.includes(:teammate).to_a
      end

      def new
        @ticket = ::Tickets::Draft.call(chat: @chat)
      end

      def create
        @ticket = @chat.file_ticket(ticket_params, by: current_teammate)
        return render(:new, status: :unprocessable_content) unless @ticket.persisted?

        flash[:notice] = "Ticket #{@ticket.number} created and attached to the chat."
        respond_to do |format|
          # Remove the popup, then refresh the page, which brings back a fresh, closed one. The popup is
          # permanent, so a refresh (or a stream replace) alone would keep it open. No request id: the page
          # skips refreshes caused by its own requests.
          format.turbo_stream do
            render turbo_stream: [ turbo_stream.remove(helpers.dom_id(@chat, :ticket_dialog)), turbo_stream.refresh(request_id: nil) ]
          end
          format.html { redirect_to inbox_chat_path(@chat), status: :see_other }
        end
      end

      private

      def ticket_params = params.expect(ticket: %i[work_item_type title description priority tags_text ai_drafted])
    end
  end
end
