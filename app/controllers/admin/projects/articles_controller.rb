module Admin
  module Projects
    class ArticlesController < BaseController
      load_and_authorize_resource through: :project, find_by: :slug, id_param: :slug

      def index
        @status = params[:status].presence_in(Article.statuses.keys)
        @articles = @articles.includes(:collection, :author).ordered
        @articles = @articles.where(status: @status) if @status
      end

      def show
      end

      def new
      end

      def create
        @article.author = current_user
        if @article.save
          redirect_to admin_project_article_path(@project, @article), notice: "Article saved as a draft."
        else
          render :new, status: :unprocessable_content
        end
      end

      def edit
      end

      def update
        if @article.update(article_params)
          redirect_to admin_project_article_path(@project, @article), notice: "Article updated."
        else
          render :edit, status: :unprocessable_content
        end
      end

      def destroy
        @article.destroy!
        redirect_to admin_project_articles_path(@project), notice: "Article deleted.", status: :see_other
      end

      private

      def article_params
        params.expect(article: [ :title, :slug, :summary, :collection_id, :position, :body, :page_paths ])
      end
    end
  end
end
