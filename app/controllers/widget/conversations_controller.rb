module Widget
  class ConversationsController < BaseController
    requires_tab "ask"

    def show
      @conversation = current_conversation
      @messages = @conversation ? @conversation.messages.to_a : []
    end
  end
end
