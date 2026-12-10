require "rails_helper"

RSpec.describe "Widget home" do
  include_context "a widget project"

  describe "the project's logo" do
    it "is shown in the header, without the visitor's token in its URL", :aggregate_failures do
      project.update!(logo: Rack::Test::UploadedFile.new(StringIO.new("<svg/>"), "image/svg+xml", original_filename: "logo.svg"))

      get widget_home_path(project.widget_key, token: token)

      assert_select "section img[alt='#{project.name} logo'][src$='/logo.svg']"
      assert_select "img[src*='token']", count: 0
    end

    it "falls back to the project's initial" do
      get widget_home_path(project.widget_key)

      assert_select "section span[aria-hidden]", text: project.name.first.upcase
    end
  end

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
    it "shows the ask box, shortcuts to Articles and Support, and all four tabs" do
      get widget_home_path(project.widget_key, token: token)

      aggregate_failures do
        expect(response.body).to include("Ask a question", "Browse articles", "Chat with the team")
        expect(response.body).not_to include("Continue your conversation")
        assert_select "nav[aria-label=Widget] a", count: 4
        assert_select "nav[aria-label=Widget] a", text: "Ask AI"
        assert_select "nav[aria-label=Widget] a[aria-current=page]", text: "Home"
      end
    end

    it "offers to continue an existing conversation" do
      create(:conversation, project: project, viewer: "visitor:#{WidgetHelpers::VISITOR}")
      get widget_home_path(project.widget_key, token: token)

      expect(response.body).to include("Continue your conversation")
    end

    it "leaves out the tabs that are switched off, and the tab bar when only Home is left", :aggregate_failures do
      create(:conversation, project: project, viewer: "visitor:#{WidgetHelpers::VISITOR}")
      project.update!(widget_tabs: %w[home])
      get widget_home_path(project.widget_key, token: token)

      expect(response.body).to include("How can we help?")
      expect(response.body).not_to include("Ask a question", "Continue your conversation", "Browse articles", "Chat with the team")
      assert_select "nav[aria-label=Widget]", count: 0
    end

    it "opens on the first tab that's on when Home is switched off" do
      project.update!(widget_tabs: %w[articles support])
      get widget_home_path(project.widget_key, token: token, path: "/v2/shop")

      expect(response).to redirect_to(widget_articles_path(project.widget_key, token: token, path: "/v2/shop"))
    end
  end

  describe "a disabled project" do
    before { project.update!(enabled: false) }

    it "says help isn't available, inside the project's sites, with no tabs", :aggregate_failures do
      get widget_home_path(project.widget_key, token: token)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Help isn't available right now")
      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors https://portal.example.com")
      expect(response.headers).not_to have_key("X-Frame-Options")
      assert_select "nav[aria-label=Widget]", count: 0
    end

    it "takes no questions" do
      expect { post widget_conversation_messages_path(project.widget_key, token: token), params: { message: { body: "hi" } } }
        .not_to change(Message, :count)
    end
  end

  it "is a 404 for an unknown widget key" do
    get widget_home_path("missing")

    expect(response).to have_http_status(:not_found)
  end
end
