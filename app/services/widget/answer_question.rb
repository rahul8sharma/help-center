module Widget
  # Records the visitor's question and replies: with the project's AI agent when it's on (a
  # pending answer that AiAnswerJob streams in), else with article suggestions (SuggestArticles).
  class AnswerQuestion < ApplicationService
    Result = Data.define(:question, :reply)

    # `roles` are the visitor's role keys, so only articles they may see are used. `user_id` is
    # the verified user's, or nil: only then may the AI read their own data.
    def initialize(conversation:, question:, roles: [], user_id: nil, suggest: SuggestArticles, job: AiAnswerJob)
      @conversation = conversation
      @question = question.to_s.squish
      @roles = roles
      @user_id = user_id
      @suggest = suggest
      @job = job
    end

    def call
      result = Conversation.transaction do
        question = @conversation.messages.create!(role: :visitor, body: @question)
        reply = ai? ? @conversation.messages.create!(role: :ai, status: :pending) : suggestion
        @conversation.update!(resolved_at: nil)
        Result.new(question:, reply:)
      end
      @job.perform_later(result.reply, user_id: @user_id, roles: @roles) if result.reply.ai?
      result
    end

    private

    def ai? = !!project.ai_agent&.enabled?

    def suggestion
      @conversation.messages.create!(role: :bot, **@suggest.call(project:, question: @question, roles: @roles))
    end

    def project = @conversation.project
  end
end
