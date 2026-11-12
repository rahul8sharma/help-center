require "rails_helper"

RSpec.describe "Projects" do
  let!(:project) { create(:project, name: "OneView") }
  let(:valid_params) do
    { project: { name: "Analytics", brand_color: "#112233", allowed_origins_text: "https://a.example.com\nhttps://b.example.com",
                 widget_tabs: [ "", "home", "articles" ] } }
  end
  let(:invalid_params) { { project: { name: "", brand_color: "red" } } }

  describe "GET /" do
    it "lists projects alphabetically, with no sign-in" do
      create(:project, name: "Analytics", description: "Numbers")
      get root_path

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body.index("Analytics")).to be < response.body.index("OneView")
        expect(response.body).to include("New project", "Numbers")
        assert_select "a[aria-label='Open OneView'][href=?]", project_path(project)
        assert_select "a[aria-label='Edit OneView'][href=?]", edit_project_path(project)
        assert_select "a[aria-label='Copy OneView'][data-turbo-frame=modal][href=?]", new_project_copy_path(project)
        assert_select "turbo-frame#modal"
      end
    end

    it "says when there are none" do
      Project.destroy_all
      get root_path

      expect(response.body).to include("No projects yet.")
    end
  end

  describe "GET /projects/:slug" do
    it "shows details, the embed snippet, the identity secret and the rotate button" do
      create(:article, project: project)
      get project_path(project)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(project.widget_key, "/widget/v1/loader.js", project.identity_secret)
        expect(response.body).to include("Rotate widget key and secret", "1 draft", "https://portal.example.com")
      end
    end

    it "explains what is missing on an unconfigured project" do
      bare = create(:project, support_email: nil, allowed_origins: [], description: "About it")
      get project_path(bare)

      expect(response.body).to include("contact requests are saved but not emailed", "browsers will refuse to show the widget", "About it")
    end

    it "is a 404 for an unknown project" do
      get project_path("missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  it "renders the new form, with every widget tab ticked", :aggregate_failures do
    get new_project_path

    expect(response.body).to include("New project", "Allowed origins", "Widget tabs")
    assert_select "input[type=checkbox][name='project[widget_tabs][]'][checked]", count: 4
    assert_select "label", text: "Ask AI"
  end

  it "refuses a project with every widget tab unticked", :aggregate_failures do
    post projects_path, params: { project: { name: "Analytics", widget_tabs: [ "" ] } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Widget tabs must include at least one tab")
  end

  describe "POST /projects" do
    it "creates the project" do
      expect { post projects_path, params: valid_params }.to change(Project, :count).by(1)

      created = Project.find_by!(slug: "analytics")
      aggregate_failures do
        expect(response).to redirect_to(project_path(created))
        expect(created.allowed_origins).to eq([ "https://a.example.com", "https://b.example.com" ])
        expect(created.widget_tabs).to eq(%w[home articles])
      end
    end

    it "re-renders the form with errors" do
      expect { post projects_path, params: invalid_params }.not_to change(Project, :count)

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("problems to fix")
      end
    end
  end

  it "renders the edit form" do
    get edit_project_path(project)

    expect(response.body).to include("Edit OneView")
  end

  describe "PATCH /projects/:slug" do
    it "switches widget tabs off", :aggregate_failures do
      patch project_path(project), params: { project: { widget_tabs: [ "", "home", "support" ] } }

      expect(project.reload.widget_tabs).to eq(%w[home support])
      follow_redirect!
      expect(response.body).to include("Home and Support")
    end

    it "updates the project" do
      patch project_path(project), params: { project: { description: "New words" } }

      aggregate_failures do
        expect(response).to redirect_to(project_path(project))
        expect(project.reload.description).to eq("New words")
      end
    end

    it "keeps the slug, and so the URL, when the project is renamed" do
      patch project_path(project), params: { project: { name: "OneView Portal", slug: "hacked" } }

      aggregate_failures do
        expect(response).to redirect_to("/projects/oneview")
        expect(project.reload).to have_attributes(name: "OneView Portal", slug: "oneview")
      end
    end

    it "re-renders the form with errors" do
      patch project_path(project), params: invalid_params

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Edit OneView")
      end
    end
  end

  it "deletes the project" do
    expect { delete project_path(project) }.to change(Project, :count).by(-1)
    expect(response).to redirect_to(projects_path)
  end
end
