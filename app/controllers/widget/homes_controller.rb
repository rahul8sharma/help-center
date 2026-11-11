module Widget
  class HomesController < BaseController
    def show
      @suggested = Articles::SuggestedForPageQuery.new(project: @project, path: page_path).call
      @collections = @project.collections.ordered
      @articles_by_collection = @project.articles.published.where.not(collection_id: nil).ordered.group_by(&:collection_id)
      @conversation = current_conversation
    end
  end
end
