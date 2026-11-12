module Widget
  # The bot: records the visitor's question, searches the project's published
  # articles and replies with the best matches (or offers to contact the team).
  class AnswerQuestion < ApplicationService
    MAX_SUGGESTIONS = 3
    FOUND = "Here are some articles that might help:"
    NOT_FOUND = "I couldn't find an article about that."

    Result = Data.define(:question, :reply)

    # `roles` are the visitor's role keys, so only articles they may see are suggested.
    def initialize(conversation:, question:, roles: [], search: Articles::SearchQuery, recorder: SearchQueries::Record)
      @conversation = conversation
      @question = question.to_s.squish
      @roles = roles
      @search = search
      @recorder = recorder
    end

    def call
      articles = @search.new(project: project, query: @question, roles: @roles, limit: MAX_SUGGESTIONS).call.to_a

      Conversation.transaction do
        question = @conversation.messages.create!(role: :visitor, body: @question)
        reply = @conversation.messages.create!(role: :bot, body: articles.any? ? FOUND : NOT_FOUND, article_ids: articles.map(&:id))
        @conversation.update!(resolved_at: nil)
        @recorder.call(project: project, query: @question, results_count: articles.size)
        Result.new(question:, reply:)
      end
    end

    private

    def project = @conversation.project
  end
end
