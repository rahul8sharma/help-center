module HelpCenter
  class FeedbacksController < BaseController
    rate_limit to: 30, within: 1.minute

    def create
      @article = published_articles.find_by!(slug: params[:article_slug])
      return head :unprocessable_content unless ArticleFeedbacks::Record.call(article: @article, visitor_token: visitor_token, reaction: params[:reaction])

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to help_center_article_path(@project.slug, @article), notice: "Thanks for your feedback!" }
      end
    end
  end
end
