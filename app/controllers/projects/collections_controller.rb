module Projects
  class CollectionsController < BaseController
    before_action :set_collection, only: %i[edit update destroy]

    def index
      @pagination = Pagination.new(@project.collections.ordered, page: params[:page])
      @collections = @pagination.records
      @article_counts = @project.articles.group(:collection_id).count
    end

    def new
      @collection = @project.collections.new
    end

    def create
      @collection = @project.collections.new(collection_params)
      if @collection.save
        redirect_to project_collections_path(@project), notice: "Collection created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @collection.update(collection_params)
        redirect_to project_collections_path(@project), notice: "Collection updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @collection.destroy!
      redirect_to project_collections_path(@project), notice: "Collection deleted.", status: :see_other
    end

    private

    def set_collection
      @collection = @project.collections.find_by!(slug: params[:slug])
    end

    def collection_params
      params.expect(collection: [ :name, :slug, :description, :icon, :position ])
    end
  end
end
