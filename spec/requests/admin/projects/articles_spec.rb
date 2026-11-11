require "rails_helper"

RSpec.describe "Admin articles" do
  include_context "signed in as an editor"

  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Ordering") }
  let!(:draft) { create(:article, project: project, title: "Draft one", collection: collection) }
  let!(:published) { create(:article, :published, project: project, title: "Live one") }

  describe "GET index" do
    it "lists every article" do
      get admin_project_articles_path(project)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Draft one", "Live one", "Ordering")
      end
    end

    it "filters by status" do
      get admin_project_articles_path(project, status: "published")

      aggregate_failures do
        expect(response.body).to include("Live one")
        expect(response.body).not_to include("Draft one")
      end
    end

    it "ignores an unknown status" do
      get admin_project_articles_path(project, status: "bogus")

      expect(response.body).to include("Draft one", "Live one")
    end

    it "says when nothing matches" do
      get admin_project_articles_path(project, status: "archived")

      expect(response.body).to include("No archived articles.")
    end

    it "is a 404 for an unknown project" do
      get admin_project_articles_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET show" do
    it "previews a draft with a Publish button" do
      create(:article_page_rule, article: draft, path_pattern: "/v2/cart*")
      get admin_project_article_path(project, draft)

      aggregate_failures do
        expect(response.body).to include("Draft one", "Some helpful words.", "Publish", "/v2/cart*", "Never")
        expect(response.body).not_to include("Unpublish", "View on the help center")
      end
    end

    it "offers Unpublish and a public link for a published article" do
      get admin_project_article_path(project, published)

      aggregate_failures do
        expect(response.body).to include("Unpublish", "View on the help center", "No pages")
      end
    end

    it "leaves out the public link while the project is unpublished" do
      project.update!(published: false)
      get admin_project_article_path(project, published)

      expect(response.body).not_to include("View on the help center")
    end
  end

  describe "GET new" do
    it "renders the editor" do
      get new_admin_project_article_path(project)

      expect(response.body).to include("trix-editor", "Suggest on these pages", "Ordering")
    end
  end

  describe "POST create" do
    let(:params) { { article: { title: "How to pay", summary: "Pay", body: "<p>Card</p>", collection_id: collection.id, page_paths: "/v2/cart*\n/v2/checkout" } } }

    it "saves a draft authored by the current user" do
      expect { post admin_project_articles_path(project), params: params }.to change(Article, :count).by(1)

      article = project.articles.find_by!(slug: "how-to-pay")
      aggregate_failures do
        expect(response).to redirect_to(admin_project_article_path(project, article))
        expect(article).to be_draft
        expect(article.author).to eq(current_user)
        expect(article.page_rules.map(&:path_pattern)).to contain_exactly("/v2/cart*", "/v2/checkout")
      end
    end

    it "re-renders the form with errors" do
      post admin_project_articles_path(project), params: { article: { title: "" } }

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("to fix:")
      end
    end
  end

  describe "GET edit" do
    it "renders the form" do
      get edit_admin_project_article_path(project, draft)

      expect(response.body).to include("Draft one")
    end
  end

  describe "PATCH update" do
    it "updates the article" do
      patch admin_project_article_path(project, draft), params: { article: { title: "Renamed" } }

      aggregate_failures do
        expect(response).to redirect_to(admin_project_article_path(project, draft.reload))
        expect(draft.title).to eq("Renamed")
      end
    end

    it "re-renders the form with errors" do
      patch admin_project_article_path(project, draft), params: { article: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "DELETE destroy" do
    it "deletes the article" do
      expect { delete admin_project_article_path(project, draft) }.to change(Article, :count).by(-1)
      expect(response).to redirect_to(admin_project_articles_path(project))
    end
  end
end
