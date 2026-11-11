module ArticleFeedbacks
  # One reaction per visitor per article; reacting again replaces the old one.
  # Returns false for an unknown reaction.
  class Record < ApplicationService
    def initialize(article:, visitor_token:, reaction:)
      @article = article
      @visitor_token = visitor_token
      @reaction = reaction.to_s
    end

    def call
      return false unless ArticleFeedback.reactions.key?(@reaction)

      ArticleFeedback.upsert(
        { article_id: @article.id, visitor_token: @visitor_token, reaction: @reaction },
        unique_by: %i[article_id visitor_token]
      )
      true
    end
  end
end
