module Admin
  module Projects
    class ConversationsController < BaseController
      def show
        @conversation = @project.conversations.find(params[:id])
        authorize! :read, @conversation
        @messages = @conversation.messages
      end
    end
  end
end
