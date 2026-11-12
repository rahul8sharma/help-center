module Inbox
  module Chats
    # Everything done to one chat; each goes back to where the teammate was (the list keeps its filters).
    class BaseController < Inbox::BaseController
      before_action { @chat = Chat.find(params[:chat_id]) }

      private

      def back(**flash) = redirect_back_or_to(inbox_chat_path(@chat), status: :see_other, **flash)

      # Why `current_teammate` can't change it.
      def locked_reason
        if @chat.closed? then "This chat is closed. Reopen it first."
        else "#{@chat.assignee.name} has this chat. Only they can reply, hand it on or close it."
        end
      end
    end
  end
end
