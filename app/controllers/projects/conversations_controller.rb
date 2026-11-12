module Projects
  class ConversationsController < BaseController
    def show
      @conversation = @project.conversations.find(params[:id])
      @messages = @conversation.messages
    end
  end
end
