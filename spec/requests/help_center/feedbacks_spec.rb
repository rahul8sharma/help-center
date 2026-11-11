require "rails_helper"

RSpec.describe "Help center article feedback" do
  let(:project) { create(:project) }
  let(:article) { create(:article, :published, project: project) }

  it "records a reaction and replaces the buttons over Turbo Stream" do
    expect {
      post help_center_article_feedback_path(project.slug, article, reaction: "sad"), as: :turbo_stream
    }.to change(ArticleFeedback, :count).by(1)

    aggregate_failures do
      expect(response.media_type).to eq(Mime[:turbo_stream])
      expect(response.body).to include(%(target="article_feedback"), "Thanks for your feedback!")
      expect(ArticleFeedback.last).to be_sad
    end
  end

  it "replaces the visitor's earlier reaction" do
    post help_center_article_feedback_path(project.slug, article, reaction: "sad")

    expect { post help_center_article_feedback_path(project.slug, article, reaction: "happy") }
      .not_to change(ArticleFeedback, :count)
    expect(ArticleFeedback.last).to be_happy
  end

  it "redirects back to the article without Turbo" do
    post help_center_article_feedback_path(project.slug, article, reaction: "neutral")

    aggregate_failures do
      expect(response).to redirect_to(help_center_article_path(project.slug, article))
      expect(flash[:notice]).to eq("Thanks for your feedback!")
    end
  end

  it "rejects an unknown reaction" do
    post help_center_article_feedback_path(project.slug, article, reaction: "angry")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "is a 404 for a draft" do
    post help_center_article_feedback_path(project.slug, create(:article, project: project), reaction: "happy")

    expect(response).to have_http_status(:not_found)
  end
end
