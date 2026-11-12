module Projects
  module DataConnectors
    class BaseController < Projects::BaseController
      before_action :set_connector

      private

      def set_connector
        @connector = @project.data_connectors.find(params[:data_connector_id])
      end
    end
  end
end
