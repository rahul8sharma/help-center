require "rails_helper"

RSpec.describe "Widget article" do
  include_context "a widget project"

  let(:article) { create(:article, :published, project: project, title: "Inviting team members") }

  describe "the Articles tab" do
    it "lists collections with their published articles" do
      collection = create(:collection, project: project, name: "Ordering", icon: "🛒")
      create(:article, :published, project: project, collection: collection, title: "Browsing the shop")
      create(:article, project: project, collection: collection, title: "Draft one")
      create(:article, :published, project: project, title: "Uncategorised")
      create(:collection, project: project, name: "Empty")
      get widget_articles_path(project.widget_key, token: token)

      aggregate_failures do
        expect(response.body).to include("Browse articles", "Ordering", "🛒", "Browsing the shop")
        expect(response.body).not_to include("Empty", "Draft one", "Uncategorised")
        assert_select "nav[aria-label=Widget] a[aria-current=page]", text: "Articles"
      end
    end

    it "says when there is nothing to browse" do
      get widget_articles_path(project.widget_key, token: token)

      expect(response.body).to include("No articles yet.")
    end

    it "is a 404 when the Articles tab is switched off" do
      project.update!(widget_tabs: %w[home ask])
      get widget_articles_path(project.widget_key, token: token)

      expect(response).to have_http_status(:not_found)
    end
  end

  it "renders the article with feedback buttons" do
    get widget_article_path(project.widget_key, article, token: token)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Inviting team members", "A short summary.", "Did this answer your question?", "Chat with the team")
    end
  end

  it "links back to the Articles tab" do
    get widget_article_path(project.widget_key, article, token: token)

    assert_select "header a[aria-label=Back][href=?]", widget_articles_path(project.widget_key, token: token)
  end

  it "stays open for the bot's answers with the Articles and Support tabs off, without a chat link", :aggregate_failures do
    project.update!(widget_tabs: %w[home ask])
    get widget_article_path(project.widget_key, article, token: token)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Chat with the team")
    assert_select "header a[aria-label=Back][href=?]", widget_home_path(project.widget_key, token: token)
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
