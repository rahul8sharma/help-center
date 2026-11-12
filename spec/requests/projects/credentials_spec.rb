require "rails_helper"

RSpec.describe "Project credentials" do
  let(:project) { create(:project) }

  describe "PATCH /projects/:slug/credentials/widget_key" do
    it "issues a new widget key only", :aggregate_failures do
      old = project.slice(:widget_key, :identity_secret, :api_key)
      patch project_credential_path(project, "widget_key")

      project.reload
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(project_settings_path(project))
      expect(flash[:notice]).to eq("New widget key issued. Update the snippet on every site that embeds this widget.")
      expect(project.widget_key).not_to eq(old["widget_key"])
      expect(project.identity_secret).to eq(old["identity_secret"])
      expect(project.api_key).to eq(old["api_key"])
    end
  end

  describe "PATCH /projects/:slug/credentials/identity_secret" do
    it "issues a new identity secret only", :aggregate_failures do
      old = project.slice(:widget_key, :identity_secret, :api_key)
      patch project_credential_path(project, "identity_secret")

      project.reload
      expect(response).to redirect_to(project_settings_path(project))
      expect(flash[:notice]).to start_with("New identity secret issued.")
      expect(project.identity_secret).not_to eq(old["identity_secret"])
      expect(project.widget_key).to eq(old["widget_key"])
      expect(project.api_key).to eq(old["api_key"])
    end
  end

  describe "PATCH /projects/:slug/credentials/api_key" do
    it "issues a new API key, forgets when the old one was used and stops the old one working", :aggregate_failures do
      project.update!(api_key_last_used_at: 1.hour.ago)
      old = project.slice(:widget_key, :identity_secret, :api_key)
      patch project_credential_path(project, "api_key")

      project.reload
      expect(response).to redirect_to(project_settings_path(project))
      expect(flash[:notice]).to eq("New API key issued. The old key stopped working; update every server that calls the API.")
      expect(project.api_key).not_to eq(old["api_key"])
      expect(project.api_key_last_used_at).to be_nil
      expect(project.widget_key).to eq(old["widget_key"])
      expect(Project.find_by_api_key(old["api_key"])).to be_nil
      expect(Project.find_by_api_key(project.api_key)).to eq(project)
    end
  end

  [ "slug", "logo", "bogus" ].each do |credential|
    it "is a 404 for #{credential.inspect}, which isn't a credential", :aggregate_failures do
      expect { patch project_credential_path(project, credential) }.not_to(change { project.reload.attributes })
      expect(response).to have_http_status(:not_found)
    end
  end

  it "is a 404 for an unknown project" do
    patch project_credential_path("missing", "api_key")

    expect(response).to have_http_status(:not_found)
  end
end
