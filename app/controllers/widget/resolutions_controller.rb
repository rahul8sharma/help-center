module Widget
  class ResolutionsController < BaseController
    requires_tab "ask"

    def create
      conversation = current_conversation || raise(ActiveRecord::RecordNotFound)
      @reply = ResolveConversation.call(conversation: conversation)

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to widget_conversation_path }
      end
    end
  end
end
