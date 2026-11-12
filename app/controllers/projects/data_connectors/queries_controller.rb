module Projects
  module DataConnectors
    # A connector's lookups: what the AI agent may read about a signed-in visitor.
    class QueriesController < BaseController
      before_action :set_query, only: %i[edit update destroy]

      def new
        @query = @connector.queries.new
      end

      def create
        @query = @connector.queries.new(query_params)
        if @query.save
          redirect_to project_data_connectors_path(@project), notice: "Lookup added."
        else
          render :new, status: :unprocessable_content
        end
      end

      def edit
      end

      def update
        if @query.update(query_params)
          redirect_to project_data_connectors_path(@project), notice: "Lookup saved."
        else
          render :edit, status: :unprocessable_content
        end
      end

      def destroy
        @query.destroy!
        redirect_to project_data_connectors_path(@project), notice: "Lookup deleted.", status: :see_other
      end

      private

      def set_query
        @query = @connector.queries.find(params[:id])
      end

      def query_params
        params.expect(data_query: [ :name, :description, :statement, :enabled ])
      end
    end
  end
end
