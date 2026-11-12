require "rails_helper"

RSpec.describe "Copying a project" do
  let!(:project) { create(:project, name: "OneView", widget_tabs: %w[home ask support]) }

  describe "GET new" do
    it "opens the prefilled form as a modal in the project list's frame", :aggregate_failures do
      get new_project_copy_path(project), headers: { "Turbo-Frame" => "modal" }

      assert_select "turbo-frame#modal dialog[data-controller=dialog]" do
        assert_select "h2", text: "Copy OneView"
        assert_select "form[action=?][data-turbo-frame=_top]", project_copy_path(project)
        assert_select "input[name='project[name]'][value='OneView (copy)']"
        assert_select "input[name='project[widget_tabs][]'][value=support][checked]"
        assert_select "input[name='project[widget_tabs][]'][value=articles]:not([checked])"
        assert_select "button[formmethod=dialog]", text: "Cancel"
        assert_select "input[type=submit][value='Create copy']"
      end
    end

    it "is a plain page when opened directly", :aggregate_failures do
      get new_project_copy_path(project)

      assert_select "dialog", count: 0
      assert_select "h1", text: "Copy OneView"
      assert_select "a[href=?]", projects_path, text: "Cancel"
    end
  end

  describe "POST create" do
    it "creates the copy with the changes from the form and opens it", :aggregate_failures do
      expect do
        post project_copy_path(project), params: { project: { name: "OneView EU", widget_tabs: [ "", "home", "articles" ] } }
      end.to change(Project, :count).by(1)

      copy = Project.find_by!(slug: "oneview-eu")
      expect(copy.widget_tabs).to eq(%w[home articles])
      expect(response).to redirect_to(project_path(copy))
      expect(flash[:notice]).to eq("OneView copied. The copy has its own widget key and identity secret.")
    end

    it "shows the form again with errors", :aggregate_failures do
      expect { post project_copy_path(project), params: { project: { name: "", widget_tabs: [ "" ] } } }.not_to change(Project, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Copy OneView", "Name can&#39;t be blank", "Widget tabs must include at least one tab")
    end
  end

  it "is a 404 for an unknown project" do
    post project_copy_path(project_slug: "missing")

    expect(response).to have_http_status(:not_found)
  end
end
