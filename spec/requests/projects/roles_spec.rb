require "rails_helper"

RSpec.describe "Project roles" do
  let(:project) { create(:project) }
  let!(:role) { create(:role, project: project, name: "Show manager", key: "sm") }

  it "lists roles with their keys and article counts", :aggregate_failures do
    create(:article, project: project, audience: :restricted, roles: [ role ])
    get project_roles_path(project)

    expect(response).to have_http_status(:ok)
    assert_select "tr", text: /Show manager/ do
      assert_select "code", text: "sm"
      assert_select "td", text: "1"
      assert_select "a[aria-label='Edit Show manager']"
      assert_select "button[aria-label='Delete Show manager']"
    end
    assert_select "nav[aria-label=Pagination]", text: /Showing 1–1 of 1 role/
  end

  it "says when there are none" do
    role.destroy!
    get project_roles_path(project)

    expect(response.body).to include("No roles yet")
  end

  it "renders the new form" do
    get new_project_role_path(project)

    assert_select "input[name='role[key]'][placeholder='made from the role']"
  end

  describe "POST create" do
    it "creates the role, making the key from the name", :aggregate_failures do
      expect { post project_roles_path(project), params: { role: { name: "Exhibitor", key: "" } } }.to change(Role, :count).by(1)

      expect(project.roles.find_by!(name: "Exhibitor").key).to eq("exhibitor")
      expect(response).to redirect_to(project_roles_path(project))
    end

    it "re-renders the form with errors", :aggregate_failures do
      post project_roles_path(project), params: { role: { name: "show MANAGER" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name has already been taken")
    end
  end

  it "renders the edit form" do
    get edit_project_role_path(project, role)

    expect(response.body).to include("Edit Show manager")
  end

  describe "PATCH update" do
    it "updates the role" do
      patch project_role_path(project, role), params: { role: { key: "show_manager" } }

      expect(role.reload.key).to eq("show_manager")
    end

    it "re-renders the form with errors" do
      patch project_role_path(project, role), params: { role: { key: "bad key" } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "deletes the role, unlinking its articles", :aggregate_failures do
    article = create(:article, project: project, audience: :restricted, roles: [ role ])

    expect { delete project_role_path(project, role) }.to change(Role, :count).by(-1)
    expect(response).to redirect_to(project_roles_path(project))
    expect(article.reload.roles).to be_empty
  end

  it "is a 404 for another project's role" do
    get edit_project_role_path(project, create(:role))

    expect(response).to have_http_status(:not_found)
  end
end
