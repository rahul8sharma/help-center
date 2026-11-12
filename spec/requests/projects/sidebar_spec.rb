require "rails_helper"

RSpec.describe "Project sidebar" do
  let(:project) { create(:project, name: "OneView") }
  let(:article) { create(:article, project: project) }
  let(:collection) { create(:collection, project: project) }
  let(:conversation) { create(:conversation, project: project) }
  let(:popup) { create(:popup, project: project) }
  let(:survey) { create(:nps_survey, project: project) }
  let(:email) { create(:email_campaign, project: project) }
  let(:contact) { create(:contact, project: project) }
  let(:source) { create(:knowledge_source, project: project) }
  let(:connector) { create(:data_connector, project: project) }

  {
    "the overview" => [ -> { project_path(project) }, "Overview", nil ],
    "the article list" => [ -> { project_articles_path(project) }, "Articles", "Articles" ],
    "an article" => [ -> { project_article_path(project, article) }, "Articles", "Articles" ],
    "the new article form" => [ -> { new_project_article_path(project) }, "Articles", "Articles" ],
    "the collection list" => [ -> { project_collections_path(project) }, "Articles", "Collections" ],
    "the edit collection form" => [ -> { edit_project_collection_path(project, collection) }, "Articles", "Collections" ],
    "the AI agent settings" => [ -> { project_ai_agent_path(project) }, "AI agent", nil ],
    "the AI knowledge" => [ -> { project_knowledge_sources_path(project) }, "AI agent", nil ],
    "a knowledge source's edit form" => [ -> { edit_project_knowledge_source_path(project, source) }, "AI agent", nil ],
    "the AI data" => [ -> { project_data_connectors_path(project) }, "AI agent", nil ],
    "a new data lookup" => [ -> { new_project_data_connector_query_path(project, connector) }, "AI agent", nil ],
    "the AI test" => [ -> { project_ai_agent_playground_path(project) }, "AI agent", nil ],
    "the AI answers" => [ -> { project_ai_agent_answers_path(project) }, "AI agent", nil ],
    "the popup list" => [ -> { project_popups_path(project) }, "Popups", nil ],
    "a popup" => [ -> { project_popup_path(project, popup) }, "Popups", nil ],
    "the new popup form" => [ -> { new_project_popup_path(project) }, "Popups", nil ],
    "the survey list" => [ -> { project_nps_surveys_path(project) }, "NPS surveys", nil ],
    "a survey's overview" => [ -> { project_nps_survey_path(project, survey) }, "NPS surveys", nil ],
    "a survey's responses" => [ -> { project_nps_survey_responses_path(project, survey) }, "NPS surveys", nil ],
    "the new survey form" => [ -> { new_project_nps_survey_path(project) }, "NPS surveys", nil ],
    "the email list" => [ -> { project_email_campaigns_path(project) }, "Emails", nil ],
    "an email" => [ -> { project_email_campaign_path(project, email) }, "Emails", nil ],
    "an email's recipients" => [ -> { project_email_campaign_recipients_path(project, email) }, "Emails", nil ],
    "the new email form" => [ -> { new_project_email_campaign_path(project) }, "Emails", nil ],
    "the contact list" => [ -> { project_contacts_path(project) }, "Contacts", nil ],
    "a contact" => [ -> { project_contact_path(project, contact) }, "Contacts", nil ],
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
      assert_select "nav[aria-label=Project] a", count: 12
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

  {
    project_ai_agent_path: "Settings", project_knowledge_sources_path: "Knowledge", project_data_connectors_path: "Data",
    project_ai_agent_playground_path: "Test", project_ai_agent_answers_path: "Answers"
  }.each do |route, tab|
    it "shows the AI agent tabs with #{tab} current", :aggregate_failures do
      get public_send(route, project)

      assert_select "nav[aria-label='AI agent'] a", count: 5
      assert_select "nav[aria-label='AI agent'] a[aria-current=page]", count: 1, text: tab
    end
  end

  it "has no AI agent tabs elsewhere" do
    get project_roles_path(project)

    assert_select "nav[aria-label='AI agent']", count: 0
  end

  it "lists the items in order" do
    get project_path(project)

    expect(css_select("nav[aria-label=Project] a").map { |link| link.text.squish })
      .to eq([ "Overview", "Articles", "AI agent", "Popups", "NPS surveys", "Emails", "Contacts", "Roles", "Report", "Activity",
              "Integration", "Settings" ])
  end

  it "is not on the project list or the project edit form", :aggregate_failures do
    get root_path
    assert_select "nav[aria-label=Project]", count: 0

    get edit_project_path(project)
    assert_select "nav[aria-label=Project]", count: 0
  end
end
