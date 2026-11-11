module HelpCenter
  class ArticlesController < BaseController
    def show
      @article = published_articles.includes(:collection).find_by!(slug: params[:slug])
      SearchQueries::RecordClick.call(article: @article, search_query_id: params[:sq])
      @feedback = @article.feedbacks.find_by(visitor_token: visitor_token)
    end
  end
end
