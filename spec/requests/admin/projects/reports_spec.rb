require "rails_helper"

RSpec.describe "Admin project report" do
  include_context "signed in as an editor"

  let(:project) { create(:project) }

  it "shows searches, gaps, feedback, contact requests and conversations" do
    article = create(:article, :published, project: project, title: "Tracking orders")
    create(:article_feedback, article: article, reaction: :sad)
    create(:search_query, project: project, query: "invoice", results_count: 0)
    create(:search_query, project: project, query: "orders", results_count: 3)
    conversation = create(:conversation, project: project, user_name: "Ada", resolved_at: Time.current)
    create(:contact_request, project: project, conversation: conversation, message: "Where is my invoice?")
    create(:contact_request, project: project, page_url: nil, name: "Bob")

    get admin_project_report_path(project)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("invoice", "orders", "Tracking orders", "Where is my invoice?", "/v2/orders", "Bob", "Ada", "Resolved")
      expect(response.body).to include(admin_project_conversation_path(project, conversation))
    end
  end

  it "has an empty state for everything" do
    get admin_project_report_path(project)

    expect(response.body).to include("Nothing in the last 30 days.", "No reactions yet.", "No one has asked for help yet.", "No conversations yet.")
  end
end
