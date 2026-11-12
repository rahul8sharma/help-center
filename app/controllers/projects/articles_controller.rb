module Projects
  class ArticlesController < BaseController
    before_action :set_article, only: %i[show edit update destroy]

    def index
      @status = params[:status].presence_in(Article.statuses.keys)
      @articles = @project.articles.includes(:collection).ordered
      @articles = @articles.where(status: @status) if @status
      @pagination = Pagination.new(@articles, page: params[:page])
      @articles = @pagination.records
    end

    def show
    end

    def new
      @article = @project.articles.new
    end

    def create
      @article = @project.articles.new(article_params)
      if @article.save
        redirect_to project_article_path(@project, @article), notice: "Article saved as a draft."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @article.update(article_params)
        redirect_to project_article_path(@project, @article), notice: "Article updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @article.destroy!
      redirect_to project_articles_path(@project), notice: "Article deleted.", status: :see_other
    end

    private

    def set_article
      @article = @project.articles.find_by!(slug: params[:slug])
    end

    def article_params
      params.expect(article: [ :title, :slug, :summary, :collection_id, :position, :body ])
    end
  end
end
