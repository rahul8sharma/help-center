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

    it "shows each project's websites, widget tabs, article count and status, with a switch", :aggregate_failures do
      create_list(:article, 2, project: project)
      create(:project, name: "Analytics", allowed_origins: [], widget_tabs: %w[home support], enabled: false)
      get root_path

      assert_select "thead th", text: /Name|Allowed websites|Widget|Articles|Status/, count: 5
      assert_select "tr", text: /OneView/ do
        assert_select "li.chip[title='https://portal.example.com']", text: "portal.example.com"
        assert_select "ul[aria-label='Widget tabs'] li.chip", count: 4
        assert_select "td", text: "2"
        assert_select ".badge", text: "Enabled"
        assert_select "form[action=?] input[name=_method][value=delete]", project_enablement_path(project)
        assert_select "button[aria-label='Disable OneView']"
      end
      assert_select "tr", text: /Analytics/ do
        assert_select ".chip", text: "None yet"
        assert_select "ul[aria-label='Widget tabs'] li", text: /\A(Home|Support)\z/, count: 2
        assert_select "td", text: "0"
        assert_select ".badge", text: "Disabled"
        assert_select "button[aria-label='Enable Analytics']"
      end
    end

    it "says when there are none" do
      Project.destroy_all
      get root_path

      expect(response.body).to include("No projects yet")
    end
  end

  describe "GET /projects/:slug" do
    it "shows details and links to Integration and Settings, without any key or secret", :aggregate_failures do
      create(:article, project: project)
      get project_path(project)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("1 draft", "Connect your site")
      assert_select "a[href=?]", project_integration_path(project), text: "Integration guide"
      assert_select "a[href=?]", project_settings_path(project), text: "Keys and settings"
      expect(response.body).not_to include(project.widget_key, project.identity_secret, project.api_key, "/widget/v1/loader.js")
      expect(response.body).not_to include("No allowed websites yet")
    end

    it "explains what is missing on an unconfigured project" do
      bare = create(:project, support_email: nil, allowed_origins: [], description: "About it")
      get project_path(bare)

      expect(response.body).to include("contact requests are saved but not emailed", "No allowed websites yet: browsers will refuse to show the widget", "About it")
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

  describe "the logo" do
    let(:logo) { Rack::Test::UploadedFile.new(StringIO.new(%(<svg xmlns="http://www.w3.org/2000/svg"/>)), "image/svg+xml", original_filename: "brand.svg") }

    it "is saved from the form and shown on the overview, the list and the menu", :aggregate_failures do
      patch project_path(project), params: { project: { logo: logo } }

      expect(project.reload.logo.filename.to_s).to eq("brand.svg")
      follow_redirect!
      assert_select "dd img[alt='OneView logo'][src$='/brand.svg']"
      assert_select "aside h1", text: "OneView"
      assert_select "aside img[src$='/brand.svg']"
      get root_path
      assert_select "td img[src$='/brand.svg']"
    end

    it "is shown on the edit form, with a way to remove it", :aggregate_failures do
      project.update!(logo: logo)

      get edit_project_path(project)

      assert_select "img[alt='Current logo'][src$='/brand.svg']"
      assert_select "input[type=checkbox][name='project[remove_logo]']"
      patch project_path(project), params: { project: { remove_logo: "1" } }
      expect(project.reload.logo).not_to be_attached
    end

    it "isn't previewed when the upload is refused", :aggregate_failures do
      text = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "text/plain", original_filename: "notes.txt")
      patch project_path(project), params: { project: { logo: text } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "img[alt='Current logo']", count: 0
    end

    it "says when there is none" do
      get project_path(project)

      expect(response.body).to include("Not set: the widget shows the project's initial")
    end

    it "is served as an SVG image that downloads when opened directly", :aggregate_failures do
      project.update!(logo: logo)

      get Rails.application.routes.url_helpers.rails_blob_path(project.logo, only_path: true)
      follow_redirect!

      expect(response.media_type).to eq("image/svg+xml")
      expect(response.headers["Content-Disposition"]).to start_with("attachment")
    end
  end

  describe "PATCH /projects/:slug" do
    it "switches widget tabs off", :aggregate_failures do
      patch project_path(project), params: { project: { widget_tabs: [ "", "home", "support" ] } }

      expect(project.reload.widget_tabs).to eq(%w[home support])
      follow_redirect!
      assert_select "ul[aria-label='Widget tabs'] li", text: /\A(Home|Support)\z/, count: 2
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

  it "has no way to delete a project", :aggregate_failures do
    expect { delete project_path(project) }.not_to change(Project, :count)
    expect(response).to have_http_status(:not_found)
  end
end
