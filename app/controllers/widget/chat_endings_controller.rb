module Widget
  # "End chat" on the visitor's side.
  class ChatEndingsController < BaseController
    requires_tab "support"

    def create
      @project.chats.open.find_by!(viewer: @widget_session.viewer_key).close!(by: :visitor)
      redirect_to widget_chat_path, status: :see_other
    end
  end
end
