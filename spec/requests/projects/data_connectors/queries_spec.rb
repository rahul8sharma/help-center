require "rails_helper"

RSpec.describe "Data connector lookups" do
  let(:project) { create(:project) }
  let(:connector) { create(:data_connector, project:) }

  def query_params(**attributes) = { data_query: { name: "My orders", description: "Their orders.", statement: "SELECT number FROM orders WHERE user_id = :user_id", **attributes } }

  it "renders the new form for SQL or an API path", :aggregate_failures do
    get new_project_data_connector_query_path(project, connector)
    expect(response.body).to include("One SELECT that uses")

    get new_project_data_connector_query_path(project, create(:data_connector, :api, project:))
    expect(response.body).to include("Fetched with GET only")
  end

  it "adds a lookup", :aggregate_failures do
    post project_data_connector_queries_path(project, connector), params: query_params

    expect(connector.queries.sole).to have_attributes(name: "My orders", project:, enabled: true)
    expect(response).to redirect_to(project_data_connectors_path(project))
    expect(flash[:notice]).to eq("Lookup added.")
  end

  it "refuses a lookup that would change data", :aggregate_failures do
    post project_data_connector_queries_path(project, connector), params: query_params(statement: "DELETE FROM orders WHERE user_id = :user_id")

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("must be one SELECT", "can&#39;t use DELETE: lookups only read data")
    expect(DataQuery.count).to eq(0)
  end

  context "with a lookup" do
    let!(:query) { create(:data_query, data_connector: connector, name: "My orders") }

    it "edits it", :aggregate_failures do
      get edit_project_data_connector_query_path(project, connector, query)
      assert_select "input[type=submit][value='Save lookup']"

      patch project_data_connector_query_path(project, connector, query), params: query_params(name: "Orders", enabled: "0")
      expect(query.reload).to have_attributes(name: "Orders", enabled: false)
      expect(flash[:notice]).to eq("Lookup saved.")
    end

    it "shows what's wrong with an edit" do
      patch project_data_connector_query_path(project, connector, query), params: query_params(statement: "SELECT 1")

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "deletes it" do
      delete project_data_connector_query_path(project, connector, query)

      expect(DataQuery.count).to eq(0)
    end

    it "is a 404 through another connector" do
      get edit_project_data_connector_query_path(project, create(:data_connector, project:), query)

      expect(response).to have_http_status(:not_found)
    end
  end
end
