module Api
  module V1
    # GET /api/v1/articles/search?q=<words>&roles=<keys>: the published articles the widget's bot
    # would suggest for `q` (Articles::SearchQuery), best first. Without `roles`, only articles for everyone.
    class SearchesController < BaseController
      LIMIT = 10

      def show
        query = params.require(:q)
        articles = Articles::SearchQuery.new(project: @project, query: query, roles: role_keys(params[:roles]), limit: LIMIT).call
        ActiveRecord::Associations::Preloader.new(records: articles, associations: %i[collection roles]).call
        render json: { data: articles.map { |article| ArticleSerializer.call(article) } }
      end
    end
  end
end
