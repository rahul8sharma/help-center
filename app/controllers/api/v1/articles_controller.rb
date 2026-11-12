module Api
  module V1
    # GET /api/v1/articles: a page of articles, published only unless `status` says otherwise.
    #   status=draft|published|archived|all, collection=<collection id>, roles=<keys> (only what those roles may see)
    # GET /api/v1/articles/:id: one article (any status) with its body.
    class ArticlesController < BaseController
      def index
        render_page(articles) { |article| ArticleSerializer.call(article) }
      end

      def show
        article = @project.articles.with_rich_text_body.includes(:collection, :roles).find_by!(slug: params[:slug])
        render json: { data: ArticleSerializer.call(article, full: true) }
      end

      private

      def articles
        scope = @project.articles.includes(:collection, :roles).ordered
        scope = status == "all" ? scope : scope.where(status: status)
        scope = scope.where(collection: @project.collections.find_by!(slug: params[:collection])) if params[:collection].present?
        params.key?(:roles) ? scope.visible_to(role_keys(params[:roles])) : scope
      end

      def status
        value = params.fetch(:status, "published")
        return value if value == "all" || Article.statuses.key?(value)

        raise ActionController::BadRequest, "status must be one of #{[ *Article.statuses.keys, "all" ].join(", ")}"
      end
    end
  end
end
