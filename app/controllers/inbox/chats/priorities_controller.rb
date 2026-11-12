module Inbox
  module Chats
    # Marks the chat as priority (POST) or not (DELETE). Priority chats top the list.
    class PrioritiesController < BaseController
      def create
        @chat.prioritize!(true, by: current_teammate)
        back
      end

      def destroy
        @chat.prioritize!(false, by: current_teammate)
        back
      end
    end
  end
end
