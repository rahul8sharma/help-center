require "rails_helper"

# The page loader.js opens in a hidden iframe on every host page: the popup that's due, or nothing.
RSpec.describe "Widget popup" do
  include_context "a widget project"

  let(:visitor_params) { { visitor: WidgetHelpers::VISITOR } }

  # After a widget request, URL helpers here pick up that page's token and path (its
  # default_url_options), so each request starts afresh from the loader's parameters.
  def get_popup(widget_key = project.widget_key, **params) = get(widget_popup_path(widget_key, token: nil, path: nil, **params))

  def identity_params(user_id: "42", roles: [], signed_roles: roles)
    { visitor: WidgetHelpers::VISITOR, user_id: user_id, roles: roles.join(","),
      user_hash: Widget::VerifyIdentity.user_hash(project: project, user_id: user_id, roles: signed_roles) }
  end

  describe "framing and cookies" do
    it "may only be framed by the project's allowed origins, and sets no cookies", :aggregate_failures do
      get_popup(**visitor_params)

      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors https://portal.example.com")
      expect(response.headers).not_to have_key("X-Frame-Options")
      expect(response.headers["Set-Cookie"]).to be_blank
    end

    it "may not be framed at all without allowed origins" do
      project.update!(allowed_origins: [])
      get_popup(**visitor_params)

      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors 'none'")
    end
  end

  describe "with a popup due" do
    let!(:popup) do
      create(:popup, :active, project: project, title: "New badge pickup times", body: "<p>Collect from <strong>Hall B</strong>.</p>",
                              footer_text: "Questions? Ask your account executive.", link_url: "https://example.com/badges",
                              link_label: "See the times")
    end

    it "shows the popup card, closable, in the project's brand", :aggregate_failures do
      get_popup(**visitor_params)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: "New badge pickup times · OneView"
      assert_select "body[style=?]", "--brand: #0f766e"
      assert_select "#popup" do
        assert_select "h1", text: "New badge pickup times"
        assert_select ".prose strong", text: "Hall B"
        assert_select "button[data-popup-close][aria-label=Close]"
        assert_select "p", text: "Questions? Ask your account executive."
        assert_select "a[href='https://example.com/badges'][target=_blank][rel='noopener noreferrer']", text: /See the times/
      end
      expect(response.body).to include("widget_popup")
    end

    it "counts the view for the visitor, and shows a once popup only once", :aggregate_failures do
      expect { get_popup(**visitor_params) }.to change(PopupView, :count).by(1)
      expect(popup.views.sole).to have_attributes(viewer: "visitor:#{WidgetHelpers::VISITOR}", views_count: 1)

      get_popup(**visitor_params)
      assert_select "#popup", count: 0
    end

    it "shows it again to another browser" do
      get_popup(**visitor_params)
      get_popup(visitor: "visitor-fedcba9876543210")

      assert_select "#popup h1", text: "New badge pickup times"
    end

    it "takes the visitor from a signed token too" do
      get_popup(token: widget_token(project, user_id: "42", verified: true))

      expect(popup.views.sole.viewer).to eq("user:42")
    end

    it "counts a verified user as one person whatever the browser", :aggregate_failures do
      get_popup(**identity_params)
      get_popup(**identity_params, visitor: "visitor-fedcba9876543210")

      assert_select "#popup", count: 0
      expect(popup.views.sole).to have_attributes(viewer: "user:42", views_count: 1)
    end
  end

  describe "the card's optional parts" do
    it "leaves out the description and footer when there are none", :aggregate_failures do
      create(:popup, :active, project: project, body: nil)
      get_popup(**visitor_params)

      assert_select "#popup h1"
      assert_select "#popup .prose", count: 0
      assert_select "#popup a", count: 0
      assert_select "#popup .border-t", count: 0
    end

    it "shows a footer without a button" do
      create(:popup, :active, project: project, footer_text: "Thanks for exhibiting.")
      get_popup(**visitor_params)

      assert_select "#popup .border-t", text: /Thanks for exhibiting\./ do
        assert_select "a", count: 0
      end
    end

    it "labels a link without button text Learn more" do
      create(:popup, :active, project: project, link_url: "https://example.com/news")
      get_popup(**visitor_params)

      assert_select "#popup a[href='https://example.com/news']", text: /Learn more/
    end
  end

  describe "with nothing due" do
    it "renders an empty page titled with the project", :aggregate_failures do
      create(:popup, project: project, title: "Not switched on")
      get_popup(**visitor_params)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: "OneView"
      assert_select "#popup", count: 0
      expect(response.body).not_to include("Not switched on")
    end
  end

  describe "a restricted popup" do
    let(:exhibitor) { create(:role, project: project, key: "exhibitor") }

    before { create(:popup, :active, project: project, title: "Exhibitors only", audience: :restricted, roles: [ exhibitor ]) }

    it "shows to a visitor whose user hash signs the role" do
      get_popup(**identity_params(roles: [ "exhibitor" ]))

      assert_select "#popup h1", text: "Exhibitors only"
    end

    it "is hidden when the user hash leaves the role out" do
      get_popup(**identity_params(roles: [ "exhibitor" ], signed_roles: []))

      assert_select "#popup", count: 0
    end

    it "is hidden from a verified visitor with another role" do
      get_popup(**identity_params(roles: [ "buyer" ]))

      assert_select "#popup", count: 0
    end

    it "is hidden from an anonymous visitor" do
      get_popup(**visitor_params)

      assert_select "#popup", count: 0
    end
  end

  describe "a disabled project" do
    before do
      create(:popup, :active, project: project, frequency: :always)
      project.update!(enabled: false)
    end

    it "shows no popup, rather than the unavailable page, and counts nothing", :aggregate_failures do
      expect { get_popup(**visitor_params) }.not_to change(PopupView, :count)

      expect(response).to have_http_status(:ok)
      assert_select "#popup", count: 0
      expect(response.body).not_to include("Help isn't available right now")
      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors https://portal.example.com")
      expect(response.headers).not_to have_key("X-Frame-Options")
    end
  end

  it "is a 404 for an unknown widget key" do
    get_popup("missing")

    expect(response).to have_http_status(:not_found)
  end
end
