module Widget
  class HomesController < BaseController
    def show
      @collections = @project.collections.ordered
      @articles_by_collection = @project.articles.published.where.not(collection_id: nil).ordered.group_by(&:collection_id)
      @conversation = current_conversation
    end
  end
end
