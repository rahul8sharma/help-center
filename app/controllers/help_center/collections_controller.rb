module HelpCenter
  class CollectionsController < BaseController
    def show
      @collection = @project.collections.find_by!(slug: params[:slug])
      @articles = published_articles.where(collection: @collection).ordered
    end
  end
end
