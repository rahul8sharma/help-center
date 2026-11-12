require "rails_helper"

RSpec.describe "Widget credentials" do
  let(:project) { create(:project) }

  it "issues a new key and identity secret" do
    old_key = project.widget_key
    old_secret = project.identity_secret
    patch project_credentials_path(project)

    project.reload
    aggregate_failures do
      expect(response).to redirect_to(project_path(project))
      expect(project.widget_key).not_to eq(old_key)
      expect(project.identity_secret).not_to eq(old_secret)
    end
  end
end
