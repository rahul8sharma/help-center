require "rails_helper"

RSpec.describe "Project settings" do
  let(:project) { create(:project, name: "OneView") }

  describe "GET /projects/:slug/settings" do
    it "shows the project ID and widget key in full, and masks the secrets until shown", :aggregate_failures do
      get project_settings_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "code", text: project.public_id
      assert_select "code", text: project.widget_key
      [ project.identity_secret, project.api_key ].each do |secret|
        assert_select "details code", text: "#{secret.first(6)}#{"•" * 16}#{secret.last(4)}"
        assert_select "details code", text: secret
      end
      assert_select "[data-clipboard-text-value=?]", project.api_key
    end

    it "offers to regenerate each credential, but not the project ID", :aggregate_failures do
      get project_settings_path(project)

      assert_select "form[action=?] button[aria-label='Regenerate Widget key']", project_credential_path(project, "widget_key")
      assert_select "form[action=?] button[aria-label='Regenerate Identity secret']", project_credential_path(project, "identity_secret")
      assert_select "form[action=?] button[aria-label='Regenerate API key']", project_credential_path(project, "api_key")
      assert_select "button[aria-label='Regenerate Project ID']", count: 0
      assert_select "form[data-turbo-confirm]", minimum: 3
    end

    it "says the API key hasn't been used yet" do
      get project_settings_path(project)

      expect(response.body).to include("Not used yet.")
    end

    it "says when the API key was last used" do
      project.update!(api_key_last_used_at: 3.hours.ago)
      get project_settings_path(project)

      expect(response.body).to include("Last used about 3 hours ago.")
    end

    it "lists the allowed websites and the status switch", :aggregate_failures do
      get project_settings_path(project)

      assert_select "li.chip", text: "https://portal.example.com"
      assert_select "button[aria-label='Disable OneView']"
      assert_select "input[type=checkbox][name='project[require_verified_identity]']:not([checked])"
    end

    it "warns when there are no allowed websites, and shows a ticked box when identity is required", :aggregate_failures do
      project.update!(allowed_origins: [], require_verified_identity: true, enabled: false)
      get project_settings_path(project)

      expect(response.body).to include("None yet: browsers refuse to show the widget on any site.")
      assert_select "input[type=checkbox][name='project[require_verified_identity]'][checked]"
      assert_select "button[aria-label='Enable OneView']"
    end

    it "is a 404 for an unknown project" do
      get project_settings_path("missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH /projects/:slug/settings" do
    it "turns on required identity verification", :aggregate_failures do
      patch project_settings_path(project), params: { project: { require_verified_identity: "1" } }

      expect(response).to redirect_to(project_settings_path(project))
      expect(flash[:notice]).to eq("Security settings saved.")
      expect(project.reload).to be_require_verified_identity
    end

    it "turns it off again" do
      project.update!(require_verified_identity: true)
      patch project_settings_path(project), params: { project: { require_verified_identity: "0" } }

      expect(project.reload).not_to be_require_verified_identity
    end

    it "changes nothing but the security setting", :aggregate_failures do
      patch project_settings_path(project), params: { project: { require_verified_identity: "1", name: "Renamed", api_key: "hc_sk_mine" } }

      project.reload
      expect(project.name).to eq("OneView")
      expect(project.api_key).not_to eq("hc_sk_mine")
    end

    it "is a 400 without the project parameters" do
      patch project_settings_path(project), params: { require_verified_identity: "1" }

      expect(response).to have_http_status(:bad_request)
    end
  end
end
