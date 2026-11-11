module Admin
  module Projects
    class CollectionsController < BaseController
      load_and_authorize_resource through: :project, find_by: :slug, id_param: :slug

      def index
        @collections = @collections.ordered
        @article_counts = @project.articles.group(:collection_id).count
      end

      def new
      end

      def create
        if @collection.save
          redirect_to admin_project_collections_path(@project), notice: "Collection created."
        else
          render :new, status: :unprocessable_content
        end
      end

      def edit
      end

      def update
        if @collection.update(collection_params)
          redirect_to admin_project_collections_path(@project), notice: "Collection updated."
        else
          render :edit, status: :unprocessable_content
        end
      end

      def destroy
        @collection.destroy!
        redirect_to admin_project_collections_path(@project), notice: "Collection deleted.", status: :see_other
      end

      private

      def collection_params
        params.expect(collection: [ :name, :slug, :description, :icon, :position ])
      end
    end
  end
end
