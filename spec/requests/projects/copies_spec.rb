require "rails_helper"

RSpec.describe "Copying a project" do
  let!(:project) { create(:project, name: "OneView") }

  it "creates the copy and opens it" do
    expect { post project_copy_path(project) }.to change(Project, :count).by(1)

    copy = Project.find_by!(slug: "oneview-copy")
    aggregate_failures do
      expect(response).to redirect_to(project_path(copy))
      expect(flash[:notice]).to eq("OneView copied. The copy has its own widget key and identity secret.")
    end
  end

  it "is a 404 for an unknown project" do
    post project_copy_path(project_slug: "missing")

    expect(response).to have_http_status(:not_found)
  end
end
