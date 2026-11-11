require "rails_helper"

RSpec.describe "Widget home" do
  include_context "a published widget project"

  describe "framing and cookies" do
    it "may only be framed by the project's allowed origins" do
      get widget_home_path(project.widget_key)

      aggregate_failures do
        expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors https://portal.example.com")
        expect(response.headers).not_to have_key("X-Frame-Options")
        expect(response.headers["Set-Cookie"]).to be_blank
      end
    end

    it "may not be framed at all without allowed origins" do
      project.update!(allowed_origins: [])
      get widget_home_path(project.widget_key)

      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors 'none'")
    end

    it "renders forms without CSRF tokens" do
      get widget_home_path(project.widget_key)

      expect(response.body).not_to include("authenticity_token", "csrf-token")
    end
  end

  describe "the session" do
    it "starts a session from the loader's parameters and threads it through every link" do
      get widget_home_path(project.widget_key, visitor: WidgetHelpers::VISITOR, name: "Ada", path: "/v2/shop")

      link = response.body[%r{href="(/widget/#{project.widget_key}/conversation\?[^"]+)"}, 1]
      token = Rack::Utils.parse_query(URI(CGI.unescapeHTML(link)).query)
      session = WidgetSession.from_token(token["token"], project: project)
      aggregate_failures do
        expect(response.body).to include("Hi Ada 👋")
        expect(token["path"]).to eq("/v2/shop")
        expect(session.visitor_token).to eq(WidgetHelpers::VISITOR)
      end
    end

    it "keeps an existing token" do
      get widget_home_path(project.widget_key, token: widget_token(project, name: "Grace"))

      expect(response.body).to include("Hi Grace 👋")
    end

    it "starts a new session when the token is bad" do
      get widget_home_path(project.widget_key, token: "forged", name: "Eve")

      expect(response.body).to include("Hi Eve 👋")
    end

    it "starts a new session when the token belongs to another project" do
      get widget_home_path(project.widget_key, token: widget_token(create(:project), name: "Mallory"))

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("Mallory")
      end
    end
  end

  describe "content" do
    it "suggests articles for the host page and lists collections" do
      collection = create(:collection, project: project, name: "Ordering", icon: "🛒")
      shop = create(:article, :published, project: project, collection: collection, title: "Browsing the shop", page_paths: "/v2/shop*")
      create(:article, :published, project: project, title: "Uncategorised")
      create(:collection, project: project, name: "Empty")
      get widget_home_path(project.widget_key, token: token, path: "/v2/shop/furniture")

      aggregate_failures do
        expect(response.body).to include("Suggested for this page", "Browse articles", "Ordering", "🛒")
        expect(response.body.scan(shop.title).size).to eq(2)
        expect(response.body).not_to include("Empty", "Uncategorised", "Continue your conversation")
      end
    end

    it "offers to continue an existing conversation" do
      create(:conversation, project: project, visitor_token: WidgetHelpers::VISITOR)
      get widget_home_path(project.widget_key, token: token)

      expect(response.body).to include("Continue your conversation")
    end

    it "shows just the ask box when there is nothing to suggest" do
      get widget_home_path(project.widget_key, token: token)

      aggregate_failures do
        expect(response.body).to include("Ask a question")
        expect(response.body).not_to include("Suggested for this page", "Browse articles")
      end
    end
  end

  it "is a 404 for an unpublished project" do
    get widget_home_path(create(:project, :unpublished).widget_key)

    expect(response).to have_http_status(:not_found)
  end
end
