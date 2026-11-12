require "rails_helper"

RSpec.describe "Project integration guide" do
  let(:project) { create(:project, name: "OneView", brand_color: "#123abc") }

  describe "GET /projects/:slug/integration" do
    it "shows the install code filled in with this project's details", :aggregate_failures do
      get project_integration_path(project)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(
        ERB::Util.html_escape(%(src="http://www.example.com/widget/v1/loader.js" data-key="#{project.widget_key}" data-color="#123abc")),
        "It works on https://portal.example.com."
      )
      assert_select "code", text: project.public_id
      assert_select "[role=radiogroup][aria-label='Install the widget'] input[type=radio]", count: IntegrationGuide::INSTALL.size
      assert_select "[role=radiogroup][aria-label='Install the widget'] input[checked][value=HTML]"
      assert_select "[role=radiogroup][aria-label='Compute userHash'] input[type=radio]", count: IntegrationGuide::USER_HASH.size
      assert_select "[role=radiogroup][aria-label='Call the REST API'] input[type=radio]", count: IntegrationGuide::API.size
    end

    it "never shows the identity secret or the API key", :aggregate_failures do
      get project_integration_path(project)

      expect(response.body).not_to include(project.identity_secret)
      expect(response.body).not_to include(project.api_key)
      expect(response.body).to include("HELP_CENTER_IDENTITY_SECRET", "HELP_CENTER_API_KEY")
    end

    it "lists every endpoint with a curl example", :aggregate_failures do
      get project_integration_path(project)

      assert_select "details summary code", count: IntegrationGuide::ENDPOINTS.size
      assert_select "details summary span", text: "DELETE"
      expect(response.body).to include("curl -X PATCH &quot;http://www.example.com/api/v1/popups/ID&quot;")
    end

    it "warns when no website may embed the widget" do
      project.update!(allowed_origins: [])
      get project_integration_path(project)

      expect(response.body).to include("Add your site to Allowed websites first:")
    end

    it "says an unverified visitor's name and email are marked unverified by default" do
      get project_integration_path(project)

      expect(response.body).to include("and their name and email are marked unverified")
    end

    it "says an unverified visitor is anonymous when verified identity is required" do
      project.update!(require_verified_identity: true)
      get project_integration_path(project)

      expect(response.body).to include("the visitor gets no roles and is treated as anonymous")
    end

    describe "role keys" do
      it "names none when the project has no roles" do
        get project_integration_path(project)

        expect(response.body).to include("Roles</a> tab.")
      end

      it "names up to four of them", :aggregate_failures do
        %w[buyer exhibitor].each { |key| create(:role, project: project, key: key) }
        get project_integration_path(project)

        assert_select "p", text: /tab \(buyer, exhibitor\)\./
      end

      it "names the first four and hints at the rest" do
        %w[a1 a2 a3 a4 a5].each { |key| create(:role, project: project, key: key) }
        get project_integration_path(project)

        assert_select "p", text: /tab \(a1, a2, a3, a4, …\)\./
      end
    end

    it "is a 404 for an unknown project" do
      get project_integration_path("missing")

      expect(response).to have_http_status(:not_found)
    end
  end
end
