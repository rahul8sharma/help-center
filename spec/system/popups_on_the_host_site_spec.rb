require "rails_helper"

# Popups through the real embed path: loader.js asks /widget/:key/popup in a hidden
# iframe on each page view and shows the answer over the host page (see widget_embed_spec).
RSpec.describe "Popups on the host site" do
  let(:project) { create(:project, name: "OneView") }
  let(:exhibitor) { create(:role, project: project, name: "Exhibitor") }

  before { project.update!(allowed_origins: [ Capybara.current_session.server.base_url ]) }

  def visit_host_page(roles: [])
    user_hash = Widget::VerifyIdentity.user_hash(project: project, user_id: "42", roles: roles)
    visit projects_path
    page.execute_script(<<~JS, project.widget_key, { "userId" => "42", "roles" => roles, "userHash" => user_hash })
      window.HelpCenter = function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
      HelpCenter("identify", arguments[1]);
      var script = document.createElement("script");
      script.src = "/widget/v1/loader.js";
      script.dataset.key = arguments[0];
      document.body.appendChild(script);
    JS
  end

  def widget = find("#help-center-widget").shadow_root

  def expect_no_popup
    expect(widget).to have_css(".launcher")
    expect(widget).to have_no_css(".popup-layer")
  end

  it "shows a popup once to a signed-in person with its role, then never again", :aggregate_failures do
    create(:popup, :active, project: project, title: "Booth photos are due", body: "<p>Upload them by Friday.</p>",
                            footer_text: "Thanks!", link_url: "https://example.com/photos", link_label: "Upload",
                            audience: :restricted, roles: [ exhibitor ])
    visit_host_page(roles: [ "exhibitor" ])

    expect(widget).to have_css(".popup-layer.visible[aria-label='Booth photos are due']")
    within_frame(widget.find(".popup-layer iframe")) do
      expect(page).to have_text("Upload them by Friday.")
      expect(page).to have_text("Thanks!")
      expect(page).to have_link("Upload", href: "https://example.com/photos") { |link| link[:target] == "_blank" }
      find("button[aria-label=Close]").click
    end
    expect(widget).to have_no_css(".popup-layer")

    visit_host_page(roles: [ "exhibitor" ])
    expect_no_popup
  end

  it "doesn't show a popup to someone without its role" do
    create(:popup, :active, project: project, audience: :restricted, roles: [ exhibitor ])
    visit_host_page

    expect_no_popup
  end

  it "shows an every-page-view popup again on the next page, and closes on a backdrop click" do
    create(:popup, :active, project: project, title: "Maintenance tonight", frequency: :always)

    2.times do
      visit_host_page
      expect(widget).to have_css(".popup-layer.visible")
      page.driver.browser.mouse.click(x: 5, y: 5) # the backdrop, outside the card
      expect(widget).to have_no_css(".popup-layer")
    end
  end

  it "shows nothing while the popup is inactive" do
    create(:popup, project: project, active: false)
    visit_host_page

    expect_no_popup
  end
end
