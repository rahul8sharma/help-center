module SearchQueries
  # Remembers which article a site search led to (first click only).
  class RecordClick < ApplicationService
    def initialize(article:, search_query_id:)
      @article = article
      @search_query_id = search_query_id
    end

    def call
      return if @search_query_id.blank?

      @article.project.search_queries
        .where(id: @search_query_id, clicked_article_id: nil)
        .update_all(clicked_article_id: @article.id, updated_at: Time.current)
    end
  end
end
