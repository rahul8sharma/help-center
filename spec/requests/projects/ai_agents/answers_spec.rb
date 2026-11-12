require "rails_helper"

RSpec.describe "AI agent answers log" do
  let(:project) { create(:project) }
  let(:conversation) { create(:conversation, project:, user_name: "Ada") }
  let(:article) { create(:article, :published, project:, title: "Finding your booth") }

  it "says when there are none" do
    get project_ai_agent_answers_path(project)

    expect(response.body).to include("No AI answers yet")
  end

  it "lists each answer with its question, status and sources, newest first", :aggregate_failures do
    create(:message, conversation:, body: "Where is my booth?")
    create(:message, :ai, conversation:, body: "It's **B12**.", article_ids: [ article.id ],
                          sources: { "docs" => [ { "path" => "docs/booth.md" } ], "lookups" => [ "My booth" ] })
    create(:message, conversation:, body: "And my order?")
    create(:message, :ai, conversation:, status: :failed, body: Widget::SuggestArticles::NOT_FOUND)
    create(:message, :pending, conversation:)
    create(:message, :pending, conversation: create(:conversation, project:), created_at: 1.hour.ago)
    create(:message, :ai, conversation: create(:conversation, project:, resolved_at: Time.current), body: "Orphan answer")
    create(:message, :ai, body: "Another project's answer")

    get project_ai_agent_answers_path(project)

    assert_select "nav[aria-label='AI agent'] a[aria-current=page]", text: "Answers"
    expect(response.body).to include("Where is my booth?", "And my order?", "Fell back", "No answer", "Answering…", "Resolved", "Orphan answer")
    expect(response.body).not_to include("Another project&#39;s answer")
    assert_select "strong", text: "B12"
    assert_select ".chip", text: "Finding your booth"
    assert_select ".chip", text: "docs/booth.md"
    assert_select ".chip", text: "My booth (lookup)"
    assert_select "a[href='#{project_conversation_path(project, conversation)}']", text: "Ada", minimum: 1
  end

  it "pages through them" do
    11.times { create(:message, :ai, conversation:) }
    get project_ai_agent_answers_path(project, page: 2)

    assert_select "nav[aria-label=Pagination]", text: /Showing 11–11 of 11 answers/
  end
end
