require "rails_helper"

# The links in a campaign email: the open-tracking image, tracked links and unsubscribing,
# found by the delivery's secret token alone.
RSpec.describe "Email links" do
  let(:project) { create(:project, name: "OneView") }
  let(:campaign) { create(:email_campaign, :sent, project: project) }
  let(:contact) { create(:contact, project: project, email: "ada@example.com") }
  let(:delivery) { create(:email_delivery, :sent, email_campaign: campaign, contact: contact) }

  def signed(url, for_delivery: delivery) = EmailDelivery.link_verifier.generate(url, purpose: for_delivery.link_purpose)

  describe "GET /email/open.gif" do
    it "counts an open and answers a tiny uncached image", :aggregate_failures do
      get email_open_path(format: :gif, token: delivery.token)
      get email_open_path(format: :gif, token: delivery.token)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/gif")
      expect(response.body.b).to eq(EmailDeliveries::OpensController::PIXEL.b)
      expect(response.headers["Cache-Control"]).to eq("no-store")
      expect(response.headers["Content-Disposition"]).to start_with("inline")
      expect(response.headers["Set-Cookie"]).to be_blank
      expect(delivery.reload.opens_count).to eq(2)
    end

    it "is a 404 for an unknown or missing token", :aggregate_failures do
      get email_open_path(format: :gif, token: "nope")
      expect(response).to have_http_status(:not_found)

      get email_open_path(format: :gif)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /email/click" do
    it "counts the click and goes on to the link", :aggregate_failures do
      get email_click_path(token: delivery.token, url: signed("https://example.com/new?a=1"))

      expect(response).to redirect_to("https://example.com/new?a=1")
      expect(delivery.reload).to have_attributes(clicks_count: 1, clicked_at: be_present, opened_at: be_present)
    end

    it "is a 404, counting nothing, for a link that wasn't signed", :aggregate_failures do
      [ "https://evil.example.com", "#{signed("https://example.com")}x", nil ].each do |url|
        get email_click_path(token: delivery.token, url: url)
        expect(response).to have_http_status(:not_found)
      end
      expect(delivery.reload.clicks_count).to eq(0)
    end

    it "is a 404 for a link signed for another delivery", :aggregate_failures do
      other = create(:email_delivery, email_campaign: campaign)
      get email_click_path(token: delivery.token, url: signed("https://example.com", for_delivery: other))

      expect(response).to have_http_status(:not_found)
      expect([ delivery.reload.clicks_count, other.reload.clicks_count ]).to eq([ 0, 0 ])
    end

    it "is a 404 for an unknown token" do
      get email_click_path(token: "nope", url: signed("https://example.com"))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /email/unsubscribe" do
    it "asks first, changing nothing", :aggregate_failures do
      get email_unsubscribe_path(token: delivery.token)

      expect(response).to have_http_status(:ok)
      assert_select "title", "Unsubscribe · OneView"
      assert_select "h1", "Unsubscribe from OneView emails?"
      assert_select "form[action=?][method=post] button", email_unsubscribe_path(token: delivery.token), text: "Unsubscribe"
      assert_select "input[name=authenticity_token]", count: 0
      expect(response.headers["Set-Cookie"]).to be_blank
      expect(contact.reload).to be_subscribed
    end

    it "says so when already unsubscribed elsewhere" do
      contact.update!(unsubscribed_at: 1.day.ago)
      get email_unsubscribe_path(token: delivery.token)

      assert_select "h1", "You're unsubscribed"
    end

    it "works after the contact was deleted" do
      delivery.contact.destroy!
      get email_unsubscribe_path(token: delivery.token)

      assert_select "h1", "Unsubscribe from OneView emails?"
    end

    it "is a 404 for an unknown token" do
      get email_unsubscribe_path(token: "nope")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /email/unsubscribe" do
    it "unsubscribes the contact from every email of the project, without a CSRF token", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true
      post email_unsubscribe_path(token: delivery.token)

      expect(response).to have_http_status(:ok)
      assert_select "h1", "You're unsubscribed"
      assert_select "p", text: "ada@example.com won't get any more emails from OneView."
      expect(delivery.reload.unsubscribed_at).to be_present
      expect(contact.reload).not_to be_subscribed
      expect(response.headers["Set-Cookie"]).to be_blank
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "takes mail apps' one-click unsubscribe" do
      post email_unsubscribe_path(token: delivery.token), params: { "List-Unsubscribe" => "One-Click" }

      expect(contact.reload).not_to be_subscribed
    end

    it "is a 404 for an unknown token" do
      post email_unsubscribe_path(token: "nope")

      expect(response).to have_http_status(:not_found)
    end
  end
end
