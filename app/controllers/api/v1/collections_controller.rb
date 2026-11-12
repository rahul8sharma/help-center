module Api
  module V1
    # GET /api/v1/collections: every collection, in the widget's order, with its published article count.
    class CollectionsController < BaseController
      def index
        counts = @project.articles.published.group(:collection_id).count
        render json: { data: @project.collections.ordered.map { |collection| CollectionSerializer.call(collection, article_count: counts.fetch(collection.id, 0)) } }
      end
    end
  end
end
