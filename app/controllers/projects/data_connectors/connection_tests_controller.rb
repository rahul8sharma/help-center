module Projects
  module DataConnectors
    # Connects and, for a database, checks the role can only read.
    class ConnectionTestsController < BaseController
      def create
        redirect_to project_data_connectors_path(@project), notice: "#{@connector.name}: #{@connector.runner.test!}"
      rescue ::DataConnectors::Error => e
        redirect_to project_data_connectors_path(@project), alert: "#{@connector.name}: #{e.message}"
      end
    end
  end
end
