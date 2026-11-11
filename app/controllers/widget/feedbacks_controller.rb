module Widget
  class FeedbacksController < BaseController
    rate_limit to: 30, within: 1.minute, with: -> { head :too_many_requests }

    def create
      @article = @project.articles.published.find_by!(slug: params[:article_slug])
      recorded = ArticleFeedbacks::Record.call(article: @article, visitor_token: @widget_session.visitor_token, reaction: params[:reaction])
      return head :unprocessable_content unless recorded

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to widget_article_path(@article) }
      end
    end
  end
end
