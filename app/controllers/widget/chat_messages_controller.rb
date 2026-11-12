module Widget
  # The visitor's next message in their open chat.
  class ChatMessagesController < BaseController
    requires_tab "support"
    rate_limit to: 30, within: 1.minute, with: -> { head :too_many_requests }

    def create
      chat = @project.chats.open.find_by!(viewer: @widget_session.viewer_key)
      body = params.expect(message: [ :body ])[:body].to_s
      chat.post!(author: "visitor", body: body) if body.strip.present?
      redirect_to widget_chat_path, status: :see_other
    end
  end
end
