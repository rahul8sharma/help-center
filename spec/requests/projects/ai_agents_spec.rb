require "rails_helper"

RSpec.describe "Project AI agent settings" do
  let(:project) { create(:project, name: "OneView") }

  def save(**attributes) = patch(project_ai_agent_path(project), params: { ai_agent: attributes })

  it "shows default settings before any are saved", :aggregate_failures do
    get project_ai_agent_path(project)

    expect(response).to have_http_status(:ok)
    assert_select "nav[aria-label='AI agent'] a[aria-current=page]", text: "Settings"
    assert_select "input[name='ai_agent[name]'][value='OneView AI']"
    assert_select "input[name='ai_agent[endpoint_url]'][value='#{AiAgent::DEFAULT_ENDPOINT}']"
    assert_select "input[name='ai_agent[api_key]'][placeholder='Not needed for Ollama']"
    assert_select "input[name='ai_agent[remove_api_key]']", count: 0
    expect(project.reload.ai_agent).to be_nil
  end

  it "warns when the widget's Ask AI tab is off" do
    project.update!(widget_tabs: %w[home support])
    get project_ai_agent_path(project)

    expect(response.body).to include("The Ask AI tab is switched off")
  end

  it "saves the settings, logging them with the key hidden", :aggregate_failures do
    save(enabled: "1", name: "Helper", endpoint_url: "http://localhost:11434/v1", model: "qwen2.5:7b", api_key: "sk-1",
         tone: "professional", guidance: "Be brief.", use_articles: "0")

    expect(response).to redirect_to(project_ai_agent_path(project))
    expect(flash[:notice]).to eq("AI agent saved.")
    expect(project.reload.ai_agent).to have_attributes(enabled: true, name: "Helper", model: "qwen2.5:7b", api_key: "sk-1",
                                                       tone: "professional", guidance: "Be brief.", use_articles: false)
    event = project.audit_events.sole
    expect(event).to have_attributes(auditable_type: "AiAgent", action: "created")
    expect(event.changeset["api_key"]).to eq([ AuditEvent::REDACTED, AuditEvent::REDACTED ])
  end

  context "with a saved API key" do
    before { create(:ai_agent, project:, api_key: "sk-saved") }

    it "never shows it, offering to remove it", :aggregate_failures do
      get project_ai_agent_path(project)

      expect(response.body).not_to include("sk-saved")
      assert_select "input[name='ai_agent[api_key]'][placeholder='Saved: leave blank to keep']"
      assert_select "input[type=checkbox][name='ai_agent[remove_api_key]']"
    end

    it "keeps it when the field is left blank, replaces it, or removes it", :aggregate_failures do
      save(api_key: "", name: "Renamed")
      expect(project.reload.ai_agent).to have_attributes(api_key: "sk-saved", name: "Renamed")

      save(api_key: "sk-new")
      expect(project.ai_agent.reload.api_key).to eq("sk-new")

      save(api_key: "sk-ignored", remove_api_key: "1")
      expect(project.ai_agent.reload.api_key).to be_nil
    end
  end

  it "shows what's wrong", :aggregate_failures do
    save(name: "", endpoint_url: "localhost")

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Name can&#39;t be blank", "must be a web address")
  end

  it "is a 404 for an unknown project" do
    get project_ai_agent_path(project_slug: "nope")

    expect(response).to have_http_status(:not_found)
  end
end
