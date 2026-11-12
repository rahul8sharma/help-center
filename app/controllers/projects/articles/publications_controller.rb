module Projects
  module Articles
    class PublicationsController < Projects::BaseController
      before_action :set_article

      def create
        ::Articles::Publish.call(article: @article)
        redirect_to project_article_path(@project, @article), notice: "Article published."
      end

      def destroy
        ::Articles::Unpublish.call(article: @article)
        redirect_to project_article_path(@project, @article), notice: "Article moved back to draft.", status: :see_other
      end

      private

      def set_article
        @article = @project.articles.find_by!(slug: params[:article_slug])
      end
    end
  end
end
