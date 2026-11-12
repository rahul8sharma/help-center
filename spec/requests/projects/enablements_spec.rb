require "rails_helper"

RSpec.describe "Enabling and disabling a project" do
  let!(:project) { create(:project, name: "OneView") }

  it "disables the project and goes back to where it was switched", :aggregate_failures do
    delete project_enablement_path(project), headers: { "Referer" => "http://www.example.com/" }

    expect(project.reload).not_to be_enabled
    expect(response).to redirect_to(root_path)
    expect(response).to have_http_status(:see_other)
    expect(flash[:notice]).to eq("OneView disabled. Its widget now says help isn't available.")
  end

  it "enables the project, falling back to its page", :aggregate_failures do
    project.update!(enabled: false)
    post project_enablement_path(project)

    expect(project.reload).to be_enabled
    expect(response).to redirect_to(project_path(project))
    expect(flash[:notice]).to eq("OneView enabled. Its widget is live again.")
  end

  it "shows the status and the switch on the project page", :aggregate_failures do
    project.update!(enabled: false)
    get project_path(project)

    assert_select ".badge", text: "Disabled"
    expect(response.body).to include("The widget tells visitors help isn't available.")
    assert_select "button[aria-label='Enable OneView']"
    expect(response.body).not_to include("Delete project")
  end

  it "is a 404 for an unknown project" do
    post project_enablement_path(project_slug: "missing")

    expect(response).to have_http_status(:not_found)
  end
end
