module Inbox
  module Chats
    # Closes the chat (POST) or reopens it (DELETE).
    class ClosuresController < BaseController
      def create
        @chat.close!(by: current_teammate) ? back(notice: "Chat closed. The visitor can rate it.") : back(alert: locked_reason)
      end

      def destroy
        if @chat.reopen!(by: current_teammate)
          back(notice: "Chat reopened.")
        elsif @chat.open?
          back(alert: "It's already open.")
        elsif @chat.assignee_id && @chat.assignee_id != current_teammate.id
          back(alert: "#{@chat.assignee.name} has this chat. Only they can reopen it.")
        else
          back(alert: "The visitor has started a new chat since; answer them there.")
        end
      end
    end
  end
end
