module Projects
  module AiAgents
    # Every answer the AI agent gave in the widget, newest first, with the question and what it used.
    class AnswersController < BaseController
      def index
        answers = Message.ai.joins(:conversation).where(conversations: { project_id: @project.id }).order(created_at: :desc, id: :desc)
        @pagination = Pagination.new(answers, page: params[:page])
        @answers = @pagination.records.includes(:conversation)
        @questions = questions_for(@answers)
      end

      private

      # Each answer's question: the visitor's last message before it.
      def questions_for(answers)
        asked = Message.visitor.where(conversation_id: answers.map(&:conversation_id)).order(:id).group_by(&:conversation_id)
        answers.to_h { |answer| [ answer.id, asked.fetch(answer.conversation_id, []).reverse.find { |question| question.id < answer.id }&.body ] }
      end
    end
  end
end
