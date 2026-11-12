require "rails_helper"

RSpec.describe "Project sidebar" do
  let(:project) { create(:project, name: "OneView") }
  let(:article) { create(:article, project: project) }
  let(:collection) { create(:collection, project: project) }
  let(:conversation) { create(:conversation, project: project) }
  let(:popup) { create(:popup, project: project) }

  {
    "the overview" => [ -> { project_path(project) }, "Overview", nil ],
    "the article list" => [ -> { project_articles_path(project) }, "Articles", "Articles" ],
    "an article" => [ -> { project_article_path(project, article) }, "Articles", "Articles" ],
    "the new article form" => [ -> { new_project_article_path(project) }, "Articles", "Articles" ],
    "the collection list" => [ -> { project_collections_path(project) }, "Articles", "Collections" ],
    "the edit collection form" => [ -> { edit_project_collection_path(project, collection) }, "Articles", "Collections" ],
    "the popup list" => [ -> { project_popups_path(project) }, "Popups", nil ],
    "a popup" => [ -> { project_popup_path(project, popup) }, "Popups", nil ],
    "the new popup form" => [ -> { new_project_popup_path(project) }, "Popups", nil ],
    "the role list" => [ -> { project_roles_path(project) }, "Roles", nil ],
    "the report" => [ -> { project_report_path(project) }, "Report", nil ],
    "a conversation" => [ -> { project_conversation_path(project, conversation) }, "Report", nil ],
    "the activity log" => [ -> { project_audit_log_path(project) }, "Activity", nil ],
    "the integration guide" => [ -> { project_integration_path(project) }, "Integration", nil ],
    "the settings" => [ -> { project_settings_path(project) }, "Settings", nil ]
  }.each do |page, (path, current_item, current_tab)|
    it "marks #{current_item} as the current item on #{page}", :aggregate_failures do
      get instance_exec(&path)

      assert_select "aside h1", text: "OneView"
      assert_select "nav[aria-label=Project] a", count: 8
      assert_select "nav[aria-label=Project] a[aria-current=page]", count: 1, text: current_item
    end

    if current_tab
      it "shows the Articles and Collections tabs on #{page}, with #{current_tab} current", :aggregate_failures do
        get instance_exec(&path)

        assert_select "nav[aria-label='Articles and collections'] a", count: 2
        assert_select "nav[aria-label='Articles and collections'] a[aria-current=page]", count: 1, text: current_tab
      end
    else
      it "has no Articles and Collections tabs on #{page}" do
        get instance_exec(&path)

        assert_select "nav[aria-label='Articles and collections']", count: 0
      end
    end
  end

  it "lists the items in order" do
    get project_path(project)

    expect(css_select("nav[aria-label=Project] a").map { |link| link.text.squish })
      .to eq(%w[Overview Articles Popups Roles Report Activity Integration Settings])
  end

  it "is not on the project list or the project edit form", :aggregate_failures do
    get root_path
    assert_select "nav[aria-label=Project]", count: 0

    get edit_project_path(project)
    assert_select "nav[aria-label=Project]", count: 0
  end
end
