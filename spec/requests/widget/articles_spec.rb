require "rails_helper"

RSpec.describe "Widget article" do
  include_context "a published widget project"

  let(:article) { create(:article, :published, project: project, title: "Inviting team members") }

  it "renders the article with feedback buttons" do
    get widget_article_path(project.widget_key, article, token: token)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Inviting team members", "A short summary.", "Did this answer your question?", "Contact the team")
    end
  end

  it "shows the visitor's earlier reaction" do
    create(:article_feedback, article: article, visitor_token: WidgetHelpers::VISITOR, reaction: :neutral)
    get widget_article_path(project.widget_key, article, token: token)

    expect(response.body).to include("Thanks for your feedback!")
  end

  it "renders an article without a summary" do
    article.update!(summary: nil)
    get widget_article_path(project.widget_key, article, token: token)

    expect(response.body).not_to include("article__summary")
  end

  it "is a 404 for a draft" do
    get widget_article_path(project.widget_key, create(:article, project: project), token: token)

    expect(response).to have_http_status(:not_found)
  end
end
