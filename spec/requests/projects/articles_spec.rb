require "rails_helper"

RSpec.describe "Project articles" do
  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Ordering") }
  let!(:draft) { create(:article, project: project, title: "Draft one", collection: collection) }
  let!(:published) { create(:article, :published, project: project, title: "Live one") }

  describe "GET index" do
    it "lists every article" do
      get project_articles_path(project)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Draft one", "Live one", "Ordering")
      end
    end

    it "filters by status" do
      get project_articles_path(project, status: "published")

      aggregate_failures do
        expect(response.body).to include("Live one")
        expect(response.body).not_to include("Draft one")
      end
    end

    it "ignores an unknown status" do
      get project_articles_path(project, status: "bogus")

      expect(response.body).to include("Draft one", "Live one")
    end

    it "says when nothing matches" do
      get project_articles_path(project, status: "archived")

      expect(response.body).to include("No archived articles.")
    end

    it "is a 404 for an unknown project" do
      get project_articles_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET show" do
    it "previews a draft with a Publish button" do
      create(:article_page_rule, article: draft, path_pattern: "/v2/cart*")
      get project_article_path(project, draft)

      aggregate_failures do
        expect(response.body).to include("Draft one", "Some helpful words.", "Publish", "/v2/cart*", "Never")
        expect(response.body).not_to include("Unpublish")
      end
    end

    it "offers Unpublish for a published article" do
      get project_article_path(project, published)

      expect(response.body).to include("Unpublish", "No pages")
    end

    it "is a 404 for another project's article" do
      get project_article_path(project, create(:article))

      expect(response).to have_http_status(:not_found)
    end
  end

  it "renders the editor for a new article" do
    get new_project_article_path(project)

    expect(response.body).to include("trix-editor", "Suggest on these pages", "Ordering")
  end

  describe "POST create" do
    let(:params) { { article: { title: "How to pay", summary: "Pay", body: "<p>Card</p>", collection_id: collection.id, page_paths: "/v2/cart*\n/v2/checkout" } } }

    it "saves a draft with its page rules" do
      expect { post project_articles_path(project), params: params }.to change(Article, :count).by(1)

      article = project.articles.find_by!(slug: "how-to-pay")
      aggregate_failures do
        expect(response).to redirect_to(project_article_path(project, article))
        expect(article).to be_draft
        expect(article.page_rules.map(&:path_pattern)).to contain_exactly("/v2/cart*", "/v2/checkout")
      end
    end

    it "re-renders the form with errors" do
      post project_articles_path(project), params: { article: { title: "" } }

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("to fix:")
      end
    end
  end

  it "renders the edit form" do
    get edit_project_article_path(project, draft)

    expect(response.body).to include("Draft one")
  end

  describe "PATCH update" do
    it "updates the article" do
      patch project_article_path(project, draft), params: { article: { title: "Renamed" } }

      aggregate_failures do
        expect(response).to redirect_to(project_article_path(project, draft.reload))
        expect(draft.title).to eq("Renamed")
      end
    end

    it "re-renders the form with errors" do
      patch project_article_path(project, draft), params: { article: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "deletes the article" do
    expect { delete project_article_path(project, draft) }.to change(Article, :count).by(-1)
    expect(response).to redirect_to(project_articles_path(project))
  end
end
