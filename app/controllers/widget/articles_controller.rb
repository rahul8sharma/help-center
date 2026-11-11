module Widget
  class ArticlesController < BaseController
    def show
      @article = @project.articles.published.find_by!(slug: params[:slug])
      @feedback = @article.feedbacks.find_by(visitor_token: @widget_session.visitor_token)
    end
  end
end
