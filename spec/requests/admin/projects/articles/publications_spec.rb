require "rails_helper"

RSpec.describe "Admin article publication" do
  include_context "signed in as an editor"

  let(:project) { create(:project) }

  describe "POST" do
    it "publishes the article" do
      article = create(:article, project: project)
      post admin_project_article_publication_path(project, article)

      aggregate_failures do
        expect(response).to redirect_to(admin_project_article_path(project, article))
        expect(article.reload).to be_published
        expect(flash[:notice]).to eq("Article published.")
      end
    end

    it "is a 404 for another project's article" do
      article = create(:article)
      post admin_project_article_publication_path(project, article)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE" do
    it "moves the article back to draft" do
      article = create(:article, :published, project: project)
      delete admin_project_article_publication_path(project, article)

      aggregate_failures do
        expect(response).to redirect_to(admin_project_article_path(project, article))
        expect(article.reload).to be_draft
      end
    end
  end
end
