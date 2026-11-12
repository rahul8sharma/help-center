module Widget
  # The bot's reply without AI: the project's best-matching published articles the visitor may
  # see, or an offer to chat with the team. Logs the question for the report.
  class SuggestArticles < ApplicationService
    MAX_SUGGESTIONS = 3
    FOUND = "Here are some articles that might help:"
    NOT_FOUND = "I couldn't find an article about that."

    def initialize(project:, question:, roles: [], search: Articles::SearchQuery, recorder: SearchQueries::Record)
      @project = project
      @question = question
      @roles = roles
      @search = search
      @recorder = recorder
    end

    # The reply's attributes: { body:, article_ids: }.
    def call
      articles = @search.new(project: @project, query: @question, roles: @roles, limit: MAX_SUGGESTIONS).call.to_a
      @recorder.call(project: @project, query: @question, results_count: articles.size)
      { body: articles.any? ? FOUND : NOT_FOUND, article_ids: articles.map(&:id) }
    end
  end
end
