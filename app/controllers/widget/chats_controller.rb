module Widget
  # The Support tab: the visitor's chat with the team, or, when they have none (or ?new=1 after one
  # ended), the screen to start one. It updates live (Turbo page refreshes, see Chat).
  class ChatsController < BaseController
    requires_tab "support"
    rate_limit to: 10, within: 10.minutes, only: :create, with: -> { head :too_many_requests }

    def show
      @chat = current_chat unless params[:new] && current_chat&.closed?
      if @chat
        @chat.mark_read_by_visitor!
        @messages = @chat.messages.for_visitor.includes(:teammate)
      else
        @chat = new_chat
      end
    end

    def create
      @chat = @project.chats.open.find_by(viewer: @widget_session.viewer_key)
      return redirect_to(widget_chat_path) if @chat # already chatting (say, in another tab): no second chat

      @chat = Chat.start(project: @project, session: @widget_session, attributes: chat_params, page_url: page_path)
      if @chat.persisted?
        redirect_to widget_chat_path
      else
        render :show, status: :unprocessable_content
      end
    end

    private

    def new_chat = @project.chats.new(name: @widget_session.name, email: @widget_session.email, first_message: params[:message].to_s.first(ChatMessage::BODY_LIMIT))

    def chat_params = params.expect(chat: %i[name email message])
  end
end
