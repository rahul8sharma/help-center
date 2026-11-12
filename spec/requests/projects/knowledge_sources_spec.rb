require "rails_helper"

RSpec.describe "Project AI knowledge sources" do
  let(:project) { create(:project) }

  def source_params(**attributes) = { knowledge_source: { name: "OneView docs", repository: "acme/docs", branch: "main", paths_text: "docs/**", **attributes } }

  it "says when there are none, and whether articles are used", :aggregate_failures do
    get project_knowledge_sources_path(project)

    assert_select "nav[aria-label='AI agent'] a[aria-current=page]", text: "Knowledge"
    expect(response.body).to include("No repositories yet")
    expect(response.body).not_to include("(switched off in Settings)")
    assert_select "turbo-cable-stream-source"

    create(:ai_agent, project:, use_articles: false)
    get project_knowledge_sources_path(project)
    expect(response.body).to include("(switched off in Settings)")
  end

  it "lists each repository with its sync status", :aggregate_failures do
    create(:knowledge_source, project:, name: "Waiting")
    create(:knowledge_source, project:, name: "Busy", status: :syncing)
    create(:knowledge_source, :ready, project:, name: "Done", chunks_count: 12, access_token: "ghp_secret")
    create(:knowledge_source, project:, name: "Broken", status: :failed, last_error: "GitHub answered 500.")

    get project_knowledge_sources_path(project)

    expect(response.body).to include("Waiting to sync", "Syncing…", "Ready", "Sync failed", "GitHub answered 500.", "12 sections from its docs, synced",
                                     "Not synced yet.", "private (token saved)")
    expect(response.body).not_to include("ghp_secret")
    assert_select "li", text: /Busy/ do
      assert_select "button[disabled]", text: "Sync now"
    end
  end

  it "renders the new form with the defaults" do
    get new_project_knowledge_source_path(project)

    assert_select "textarea[name='knowledge_source[paths_text]']", text: "README.md\ndocs/**"
  end

  it "adds a repository from a pasted address and syncs it", :aggregate_failures do
    expect { post project_knowledge_sources_path(project), params: source_params(repository: "https://github.com/acme/docs.git", access_token: "ghp_1") }
      .to have_enqueued_job(SyncKnowledgeSourceJob)

    expect(project.knowledge_sources.sole).to have_attributes(repository: "acme/docs", paths: [ "docs/**" ], access_token: "ghp_1")
    expect(response).to redirect_to(project_knowledge_sources_path(project))
    expect(flash[:notice]).to eq("Repository added. Syncing its docs…")
  end

  it "shows what's wrong with a new one" do
    post project_knowledge_sources_path(project), params: source_params(repository: "nope")

    expect(response).to have_http_status(:unprocessable_content)
  end

  context "with a saved repository" do
    let!(:source) { create(:knowledge_source, project:, name: "Docs", access_token: "ghp_saved") }

    it "edits it without showing the token", :aggregate_failures do
      get edit_project_knowledge_source_path(project, source)

      expect(response.body).not_to include("ghp_saved")
      assert_select "input[name='knowledge_source[access_token]'][placeholder='Saved: leave blank to keep']"
      assert_select "input[type=submit][value='Save and sync']"
    end

    it "keeps, replaces or removes the token, syncing each time", :aggregate_failures do
      expect { patch project_knowledge_source_path(project, source), params: source_params(access_token: "") }.to have_enqueued_job(SyncKnowledgeSourceJob).with(source)
      expect(source.reload.access_token).to eq("ghp_saved")
      expect(flash[:notice]).to eq("Repository saved. Syncing its docs…")

      patch project_knowledge_source_path(project, source), params: source_params(access_token: "ghp_new")
      expect(source.reload.access_token).to eq("ghp_new")

      patch project_knowledge_source_path(project, source), params: source_params(remove_access_token: "1")
      expect(source.reload.access_token).to be_nil
    end

    it "shows what's wrong with an edit" do
      patch project_knowledge_source_path(project, source), params: source_params(branch: "bad branch")

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "syncs it on request" do
      expect { post project_knowledge_source_sync_path(project, source) }.to have_enqueued_job(SyncKnowledgeSourceJob).with(source)
      expect(flash[:notice]).to eq("Syncing Docs…")
    end

    it "removes it with its docs", :aggregate_failures do
      create(:knowledge_chunk, knowledge_source: source)
      delete project_knowledge_source_path(project, source)

      expect(response).to redirect_to(project_knowledge_sources_path(project))
      expect(KnowledgeChunk.count).to eq(0)
      expect(project.knowledge_sources).to be_empty
    end
  end

  it "is a 404 for another project's repository", :aggregate_failures do
    other = create(:knowledge_source)

    get edit_project_knowledge_source_path(project, other)
    expect(response).to have_http_status(:not_found)
    post project_knowledge_source_sync_path(project, other)
    expect(response).to have_http_status(:not_found)
  end
end
