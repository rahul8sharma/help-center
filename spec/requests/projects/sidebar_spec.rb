require "rails_helper"

RSpec.describe "Project sidebar" do
  let(:project) { create(:project, name: "OneView") }
  let(:article) { create(:article, project: project) }
  let(:conversation) { create(:conversation, project: project) }

  {
    "the overview" => [ -> { project_path(project) }, "Overview" ],
    "the article list" => [ -> { project_articles_path(project) }, "Articles" ],
    "an article" => [ -> { project_article_path(project, article) }, "Articles" ],
    "the new article form" => [ -> { new_project_article_path(project) }, "Articles" ],
    "the collection list" => [ -> { project_collections_path(project) }, "Collections" ],
    "the report" => [ -> { project_report_path(project) }, "Report" ],
    "a conversation" => [ -> { project_conversation_path(project, conversation) }, "Report" ]
  }.each do |page, (path, current)|
    it "marks #{current} as the current item on #{page}", :aggregate_failures do
      get instance_exec(&path)

      assert_select "aside h1", text: "OneView"
      assert_select "nav[aria-label=Project] a", count: 4
      assert_select "nav[aria-label=Project] a[aria-current=page]", count: 1, text: current
    end
  end

  it "is not on the project list or the project edit form", :aggregate_failures do
    get root_path
    assert_select "nav[aria-label=Project]", count: 0

    get edit_project_path(project)
    assert_select "nav[aria-label=Project]", count: 0
  end
end
