module Widget
  class ArticlesController < BaseController
    # Article pages stay open with the Articles tab off: the bot's answers link to them.
    requires_tab "articles", only: :index

    def index
      @collections = @project.collections.ordered
      @articles_by_collection = @project.articles.published.where.not(collection_id: nil).ordered.group_by(&:collection_id)
    end

    def show
      @article = @project.articles.published.find_by!(slug: params[:slug])
      @feedback = @article.feedbacks.find_by(visitor_token: @widget_session.visitor_token)
    end
  end
end
