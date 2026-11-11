require "rails_helper"

RSpec.describe "Admin projects" do
  let!(:project) { create(:project, name: "OneView") }
  let(:valid_params) { { project: { name: "Analytics", brand_color: "#112233", allowed_origins_text: "https://a.example.com\nhttps://b.example.com", published: "1" } } }
  let(:invalid_params) { { project: { name: "", brand_color: "red" } } }

  describe "GET /admin/projects" do
    it_behaves_like "an action that requires signing in" do
      let(:perform) { get admin_projects_path }
    end

    context "as an admin" do
      include_context "signed in as an admin"

      it "lists projects alphabetically with a New button" do
        create(:project, :unpublished, name: "Analytics")
        get admin_projects_path

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(response.body.index("Analytics")).to be < response.body.index("OneView")
          expect(response.body).to include("New project", "Draft", "Published")
        end
      end
    end

    context "as an editor" do
      include_context "signed in as an editor"

      it "lists projects without a New button" do
        get admin_root_path

        aggregate_failures do
          expect(response.body).to include("OneView")
          expect(response.body).not_to include("New project")
        end
      end

      it "says when there are none" do
        Project.destroy_all
        get admin_projects_path

        expect(response.body).to include("No projects yet.")
      end
    end
  end

  describe "GET /admin/projects/:slug" do
    context "as an admin" do
      include_context "signed in as an admin"

      it "shows details, the embed snippet, the secret and rotate button" do
        create(:article, project: project)
        get admin_project_path(project)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(project.widget_key, "/widget/v1/loader.js", project.identity_secret)
          expect(response.body).to include("Rotate widget key and secret", "1 draft", "https://portal.example.com")
          expect(response.body).to include(help_center_project_path(project.slug))
        end
      end

      it "explains what is missing on an unpublished, unconfigured project" do
        bare = create(:project, :unpublished, support_email: nil, allowed_origins: [], description: "About it")
        get admin_project_path(bare)

        aggregate_failures do
          expect(response.body).to include("Publish the project to open", "contact requests are saved but not emailed")
          expect(response.body).to include("browsers will refuse to show the widget", "About it", "Not published")
        end
      end
    end

    context "as an editor" do
      include_context "signed in as an editor"

      it "hides the secret and the admin-only buttons" do
        get admin_project_path(project)

        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include(project.identity_secret, "Rotate widget key", "Edit project", "Delete project")
        end
      end
    end

    it "is a 404 for an unknown project" do
      sign_in create(:user, :admin)
      get admin_project_path("missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /admin/projects/new" do
    include_context "signed in as an admin"

    it "renders the form" do
      get new_admin_project_path

      expect(response.body).to include("New project", "Allowed origins")
    end
  end

  describe "POST /admin/projects" do
    context "as an admin" do
      include_context "signed in as an admin"

      it "creates the project" do
        expect { post admin_projects_path, params: valid_params }.to change(Project, :count).by(1)

        created = Project.find_by!(slug: "analytics")
        aggregate_failures do
          expect(response).to redirect_to(admin_project_path(created))
          expect(created.allowed_origins).to eq([ "https://a.example.com", "https://b.example.com" ])
          expect(created).to be_published
        end
      end

      it "re-renders the form with errors" do
        expect { post admin_projects_path, params: invalid_params }.not_to change(Project, :count)

        aggregate_failures do
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("problems to fix")
        end
      end
    end

    it_behaves_like "an action editors may not take" do
      let(:perform) { post admin_projects_path, params: valid_params }
    end
  end

  describe "GET /admin/projects/:slug/edit" do
    include_context "signed in as an admin"

    it "renders the form" do
      get edit_admin_project_path(project)

      expect(response.body).to include("Edit OneView")
    end
  end

  describe "PATCH /admin/projects/:slug" do
    include_context "signed in as an admin"

    it "updates the project" do
      patch admin_project_path(project), params: { project: { description: "New words" } }

      aggregate_failures do
        expect(response).to redirect_to(admin_project_path(project))
        expect(project.reload.description).to eq("New words")
      end
    end

    it "re-renders the form with errors" do
      patch admin_project_path(project), params: invalid_params

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Edit OneView")
      end
    end
  end

  describe "DELETE /admin/projects/:slug" do
    context "as an admin" do
      include_context "signed in as an admin"

      it "deletes the project" do
        expect { delete admin_project_path(project) }.to change(Project, :count).by(-1)
        expect(response).to redirect_to(admin_projects_path)
      end
    end

    it_behaves_like "an action editors may not take" do
      let(:perform) { delete admin_project_path(project) }
    end
  end
end
