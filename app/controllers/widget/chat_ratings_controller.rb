module Widget
  # How the visitor rates their ended chat (Chat::RATINGS).
  class ChatRatingsController < BaseController
    requires_tab "support"

    def create
      chat = current_chat or raise ActiveRecord::RecordNotFound
      chat.rate!(params[:rating])
      redirect_to widget_chat_path, status: :see_other
    end
  end
end
