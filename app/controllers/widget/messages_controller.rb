module Widget
  class MessagesController < BaseController
    requires_tab "ask"
    rate_limit to: 20, within: 1.minute, with: -> { head :too_many_requests }

    def create
      question = params.dig(:message, :body).to_s.squish.first(1_000)
      return redirect_to(widget_conversation_path) if question.empty?

      conversation = OpenConversation.call(project: @project, session: @widget_session, page_url: page_path)
      @result = AnswerQuestion.call(conversation: conversation, question: question, roles: @widget_session.roles,
                                     user_id: (@widget_session.user_id if @widget_session.verified?))

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to widget_conversation_path }
      end
    end
  end
end
