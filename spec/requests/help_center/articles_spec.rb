require "rails_helper"

RSpec.describe "Help center article" do
  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Ordering") }
  let(:article) { create(:article, :published, project: project, collection: collection, title: "Tracking orders", summary: "Where is it?") }

  it "renders the article with breadcrumbs, description and feedback buttons" do
    get help_center_article_path(project.slug, article)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Tracking orders", "Some helpful words.", "Ordering", %(<meta name="description" content="Where is it?">))
      expect(response.body).to include("Did this answer your question?", "😞", "😐", "😃")
    end
  end

  it "renders an article without a collection or summary" do
    bare = create(:article, :published, project: project, summary: nil)
    get help_center_article_path(project.slug, bare)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(%(name="description"))
    end
  end

  it "records the click on the search result that led here" do
    search_query = create(:search_query, project: project)
    get help_center_article_path(project.slug, article, sq: search_query.id)

    expect(search_query.reload.clicked_article).to eq(article)
  end

  it "remembers the visitor's reaction" do
    get help_center_article_path(project.slug, article)
    post help_center_article_feedback_path(project.slug, article, reaction: "happy")
    get help_center_article_path(project.slug, article)

    aggregate_failures do
      expect(response.body).to include("Thanks for your feedback!")
      expect(response.body).to match(/aria-label="Yes" aria-pressed="true"|aria-pressed="true"[^>]*aria-label="Yes"/)
    end
  end

  it "is a 404 for a draft" do
    get help_center_article_path(project.slug, create(:article, project: project))

    expect(response).to have_http_status(:not_found)
  end
end
