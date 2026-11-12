require "rails_helper"

RSpec.describe "Project AI data connectors" do
  let(:project) { create(:project) }

  it "says when there are none" do
    get project_data_connectors_path(project)

    expect(response.body).to include("No data connectors yet")
  end

  it "lists connectors with their lookups, never their passwords", :aggregate_failures do
    connector = create(:data_connector, project:, name: "Portal DB", connection_url: "postgres://reader:s3cret@db/portal?password=x2")
    create(:data_query, data_connector: connector, name: "My booth", description: "Their booth.")
    create(:data_query, data_connector: connector, name: "Old lookup", enabled: false)
    create(:data_connector, :api, project:, name: "Portal API")

    get project_data_connectors_path(project)

    assert_select "nav[aria-label='AI agent'] a[aria-current=page]", text: "Data"
    expect(response.body).to include("Portal DB", "Postgres database", "postgres://reader:•••@db/portal?password=•••", "My booth", "Their booth.",
                                     "Portal API", "HTTP API", "No lookups yet")
    expect(response.body).not_to include("s3cret", "x2")
    assert_select ".badge", text: "Off"
  end

  it "adds a database or an API, falling back to a database", :aggregate_failures do
    get new_project_data_connector_path(project, kind: "api")
    assert_select "input[name='data_connector[signing_secret]']"

    [ nil, "mysql" ].each do |kind|
      get new_project_data_connector_path(project, kind:)
      assert_select "input[name='data_connector[kind]'][value=postgres]"
      expect(response.body).to include("CREATE ROLE help_center_ai")
    end
  end

  it "creates one, then asks for a test and lookups", :aggregate_failures do
    post project_data_connectors_path(project), params: { data_connector: { name: "Portal API", kind: "api", connection_url: "https://p.example.com/api",
                                                                            signing_secret: "a-signing-secret-of-32-characters" } }

    expect(project.data_connectors.sole).to have_attributes(kind: "api", signing_secret: "a-signing-secret-of-32-characters")
    expect(flash[:notice]).to eq("Connector added. Test it, then add lookups.")
  end

  it "shows what's wrong with a new one" do
    post project_data_connectors_path(project), params: { data_connector: { name: "", kind: "postgres", connection_url: "" } }

    expect(response).to have_http_status(:unprocessable_content)
  end

  context "with a saved connector" do
    let!(:connector) { create(:data_connector, :api, project:, name: "Portal API") }

    it "edits it without showing the secrets", :aggregate_failures do
      get edit_project_data_connector_path(project, connector)

      expect(response.body).not_to include("a-signing-secret")
      assert_select "input[name='data_connector[connection_url]'][placeholder='Saved: https://portal.example.com/api (leave blank to keep)']"
      assert_select "input[name='data_connector[signing_secret]'][placeholder='Saved: leave blank to keep']"
      assert_select "input[name='data_connector[kind]']", count: 0
    end

    it "keeps blank secrets, changes others, and never its kind", :aggregate_failures do
      patch project_data_connector_path(project, connector), params: { data_connector: { name: "Renamed", kind: "postgres", connection_url: "", signing_secret: "" } }
      expect(connector.reload).to have_attributes(name: "Renamed", kind: "api", connection_url: "https://portal.example.com/api",
                                                  signing_secret: "a-signing-secret-of-32-characters")
      expect(flash[:notice]).to eq("Connector saved.")

      patch project_data_connector_path(project, connector), params: { data_connector: { connection_url: "https://new.example.com", signing_secret: "another-secret-of-32-characters!" } }
      expect(connector.reload).to have_attributes(connection_url: "https://new.example.com", signing_secret: "another-secret-of-32-characters!")
    end

    it "shows what's wrong with an edit" do
      patch project_data_connector_path(project, connector), params: { data_connector: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "deletes it with its lookups", :aggregate_failures do
      create(:data_query, :api, data_connector: connector)
      delete project_data_connector_path(project, connector)

      expect(response).to redirect_to(project_data_connectors_path(project))
      expect([ DataConnector.count, DataQuery.count ]).to eq([ 0, 0 ])
    end

    it "tests it", :aggregate_failures do
      allow(DataConnectors::Api).to receive(:new).and_return(instance_double(DataConnectors::Api, test!: "The API answered 200."))
      post project_data_connector_connection_test_path(project, connector)
      expect(flash[:notice]).to eq("Portal API: The API answered 200.")

      allow(DataConnectors::Api).to receive(:new).and_return(instance_double(DataConnectors::Api).tap { |api| allow(api).to receive(:test!).and_raise(DataConnectors::Error, "Couldn't reach the API (ECONNREFUSED).") })
      post project_data_connector_connection_test_path(project, connector)
      expect(flash[:alert]).to eq("Portal API: Couldn't reach the API (ECONNREFUSED).")
    end
  end

  it "is a 404 for another project's connector", :aggregate_failures do
    other = create(:data_connector)

    get edit_project_data_connector_path(project, other)
    expect(response).to have_http_status(:not_found)
    get new_project_data_connector_query_path(project, other)
    expect(response).to have_http_status(:not_found)
  end
end
