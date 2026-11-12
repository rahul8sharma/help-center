module Projects
  # Where the AI agent reads a signed-in visitor's own data, each with its lookups (DataQuery).
  class DataConnectorsController < BaseController
    before_action :set_connector, only: %i[edit update destroy]

    def index
      @connectors = @project.data_connectors.ordered.includes(:queries)
    end

    def new
      @connector = @project.data_connectors.new(kind: params[:kind].presence_in(DataConnector::KINDS.keys) || "postgres")
    end

    def create
      @connector = @project.data_connectors.new(connector_params)
      if @connector.save
        redirect_to project_data_connectors_path(@project), notice: "Connector added. Test it, then add lookups."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @connector.update(connector_params)
        redirect_to project_data_connectors_path(@project), notice: "Connector saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @connector.destroy!
      redirect_to project_data_connectors_path(@project), notice: "Connector deleted, with its lookups.", status: :see_other
    end

    private

    def set_connector
      @connector = @project.data_connectors.find(params[:id])
    end

    # The connection and signing secret are never shown back: left blank, they stay as saved.
    # The kind is chosen when the connector is added.
    def connector_params
      attributes = params.expect(data_connector: [ :name, :kind, :connection_url, :signing_secret ])
      attributes.delete(:kind) if @connector&.persisted?
      attributes.delete(:connection_url) if @connector&.persisted? && attributes[:connection_url].blank?
      attributes.delete(:signing_secret) if attributes[:signing_secret].blank?
      attributes
    end
  end
end
