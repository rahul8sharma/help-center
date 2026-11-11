require "rails_helper"

RSpec.describe "Admin widget credentials" do
  let(:project) { create(:project) }

  context "as an admin" do
    include_context "signed in as an admin"

    it "issues a new key and secret" do
      old_key = project.widget_key
      old_secret = project.identity_secret
      patch admin_project_credentials_path(project)

      project.reload
      aggregate_failures do
        expect(response).to redirect_to(admin_project_path(project))
        expect(project.widget_key).not_to eq(old_key)
        expect(project.identity_secret).not_to eq(old_secret)
      end
    end
  end

  it_behaves_like "an action editors may not take" do
    let(:perform) { patch admin_project_credentials_path(project) }
  end
end
