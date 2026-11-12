require "rails_helper"

RSpec.describe "AI agent test playground" do
  let(:project) { create(:project) }
  let(:article) { create(:article, :published, project:, title: "Finding your booth") }
  let(:chunk) { create(:knowledge_chunk, knowledge_source: create(:knowledge_source, project:, repository: "acme/docs"), path: "docs/booth.md", heading: "Booths") }
  let(:booth) { build(:data_query, name: "My booth") }
  let(:orders) { build(:data_query, name: "My orders") }

  def ask(**params) = post(project_ai_agent_playground_path(project), params:)

  def result(text: "Your booth is B12.", articles: [], chunks: [], lookups: [])
    Ai::Answer::Result.new(text:, articles:, chunks:, lookups:)
  end

  it "shows the form and an empty result before asking", :aggregate_failures do
    get project_ai_agent_playground_path(project)

    assert_select "nav[aria-label='AI agent'] a[aria-current=page]", text: "Test"
    assert_select "textarea[name=question]"
    expect(response.body).to include("The answer, and the articles, docs and data it used, show here.")
  end

  it "asks nothing for a blank question" do
    allow(Ai::Answer).to receive(:call)
    ask(question: "  ")

    expect(Ai::Answer).not_to have_received(:call)
  end

  it "answers as the user and roles given, showing what it used", :aggregate_failures do
    lookups = [ Ai::Answer::Lookup.new(query: booth, rows: [ { "booth_number" => "B12" } ], error: nil),
                Ai::Answer::Lookup.new(query: orders, rows: [], error: "statement timeout") ]
    allow(Ai::Answer).to receive(:call).and_return(result(text: "Your booth is **B12**.", articles: [ article ], chunks: [ chunk ], lookups:))

    ask(question: " Where is   my booth? ", user_id: " 42 ", roles: "exhibitor, buyer")

    expect(Ai::Answer).to have_received(:call).with(agent: an_instance_of(AiAgent), question: "Where is my booth?", user_id: "42",
                                                    roles: %w[exhibitor buyer])
    assert_select "strong", text: "B12"
    assert_select "a[href='#{project_article_path(project, article)}']", text: "Finding your booth"
    assert_select "a[href='https://github.com/acme/docs/blob/main/docs/booth.md']", text: "docs/booth.md › Booths"
    expect(response.body).to include("Lookups for user <code>42</code>", "My booth", "&quot;booth_number&quot;: &quot;B12&quot;", "statement timeout")
  end

  it "says when nothing was found and no lookup was needed", :aggregate_failures do
    allow(Ai::Answer).to receive(:call).and_return(result(text: ""))
    ask(question: "Hello", user_id: "42")

    expect(response.body).to include("(no answer: the widget would suggest articles instead)", "Nothing matched",
                                     "the question didn't need this user's data, and there are none to pick from")
  end

  it "doesn't say there are none to pick from when lookups exist" do
    create(:data_query, data_connector: create(:data_connector, project:))
    allow(Ai::Answer).to receive(:call).and_return(result)
    ask(question: "Hello", user_id: "42")

    expect(response.body).to include("the question didn't need this user's data.")
  end

  it "says nothing about lookups for an anonymous visitor" do
    allow(Ai::Answer).to receive(:call).and_return(result)
    ask(question: "Hello")

    expect(response.body).not_to include("this user's data")
  end

  it "shows why the model couldn't answer" do
    allow(Ai::Answer).to receive(:call).and_raise(Ai::Client::Error, "Couldn't reach the model server.")
    ask(question: "Hello")

    assert_select "[role=alert]", text: "Couldn't reach the model server."
  end
end
