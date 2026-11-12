require "rails_helper"

# The real embed path: a host page loads public/widget/v1/loader.js, which mounts
# the launcher in a shadow root and opens the widget in an iframe.
RSpec.describe "Embedding the widget with the loader" do
  let(:project) { create(:project, name: "OneView") }

  before do
    project.update!(allowed_origins: [ Capybara.current_session.server.base_url ])
    create(:article, :published, project: project, title: "Browsing the shop", page_paths: "/v2/shop*")
  end

  def widget = find("#help-center-widget").shadow_root

  it "opens on the launcher, suggests articles for the host path and closes again" do
    visit demo_path(as: "/v2/shop")

    widget.find(".launcher").click
    within_frame(widget.find("iframe")) do
      expect(page).to have_text(/suggested for this page/i)
      expect(page).to have_link("Browsing the shop")
    end

    widget.find(".launcher").click
    expect(widget).to have_no_css("iframe", visible: :visible)
  end

  it "passes a verified identity to the conversation" do
    visit demo_path(user_id: "42", name: "Ada", verified: "1")

    within_frame(widget.find("iframe")) do
      expect(page).to have_text("Hi Ada")
      fill_in "Ask a question", with: "shop"
      click_button "Send"
      expect(page).to have_link("Browsing the shop")
    end
    expect(project.conversations.last).to have_attributes(external_user_id: "42", identity_verified: true)
  end
end
