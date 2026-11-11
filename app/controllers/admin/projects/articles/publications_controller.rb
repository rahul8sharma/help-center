module Admin
  module Projects
    module Articles
      class PublicationsController < Admin::Projects::BaseController
        before_action :set_article

        def create
          ::Articles::Publish.call(article: @article)
          redirect_to admin_project_article_path(@project, @article), notice: "Article published."
        end

        def destroy
          ::Articles::Unpublish.call(article: @article)
          redirect_to admin_project_article_path(@project, @article), notice: "Article moved back to draft.", status: :see_other
        end

        private

        def set_article
          @article = @project.articles.find_by!(slug: params[:article_slug])
          authorize! :update, @article
        end
      end
    end
  end
end
