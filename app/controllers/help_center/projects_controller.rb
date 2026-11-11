module HelpCenter
  class ProjectsController < BaseController
    skip_before_action :set_project, only: :index

    def index
      @projects = Project.published.alphabetical
    end

    def show
      @collections = @project.collections.ordered
      @article_counts = published_articles.group(:collection_id).count
      @uncategorised = published_articles.where(collection_id: nil).ordered
    end
  end
end
