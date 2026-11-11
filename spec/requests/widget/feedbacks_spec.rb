require "rails_helper"

RSpec.describe "Widget article feedback" do
  include_context "a published widget project"

  let(:article) { create(:article, :published, project: project) }

  it "records the reaction against the widget visitor over Turbo Stream" do
    post widget_article_feedback_path(project.widget_key, article, reaction: "happy", token: token), as: :turbo_stream

    aggregate_failures do
      expect(ArticleFeedback.last).to have_attributes(visitor_token: WidgetHelpers::VISITOR, reaction: "happy")
      expect(response.body).to include(%(target="article_feedback"), "Thanks for your feedback!")
    end
  end

  it "redirects to the article for a plain form post" do
    post widget_article_feedback_path(project.widget_key, article, reaction: "sad", token: token)

    expect(response).to redirect_to(%r{/articles/#{article.slug}\?})
  end

  it "rejects an unknown reaction" do
    post widget_article_feedback_path(project.widget_key, article, reaction: "meh", token: token)

    expect(response).to have_http_status(:unprocessable_content)
  end
end
