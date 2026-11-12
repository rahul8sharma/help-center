require "rails_helper"

# The real embed path: a host page loads public/widget/v1/loader.js, which mounts the
# launcher in a shadow root and opens the widget in an iframe. Any page of this app
# stands in for the host site; the spec injects the snippet the way a host's HTML would.
RSpec.describe "Embedding the widget with the loader" do
  let(:project) { create(:project, name: "OneView") }

  before do
    project.update!(allowed_origins: [ Capybara.current_session.server.base_url ])
    collection = create(:collection, project: project, name: "Ordering")
    create(:article, :published, project: project, collection: collection, title: "Browsing the shop")
  end

  def embed(identity: nil)
    visit projects_path
    page.execute_script(<<~JS, project.widget_key, identity)
      window.HelpCenter = function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
      if (arguments[1]) { HelpCenter("identify", arguments[1]); HelpCenter("open"); }
      var script = document.createElement("script");
      script.src = "/widget/v1/loader.js";
      script.dataset.key = arguments[0];
      document.body.appendChild(script);
    JS
  end

  def widget = find("#help-center-widget").shadow_root

  it "opens on the launcher, lists the collections and closes again" do
    embed

    widget.find(".launcher").click
    within_frame(widget.find(".panel iframe")) do
      click_link "Articles"
      find("summary", text: "Ordering").click
      expect(page).to have_link("Browsing the shop")
    end

    widget.find(".launcher").click
    expect(widget).to have_no_css(".panel iframe", visible: :visible)
  end

  it "passes a verified identity to the conversation" do
    user_hash = Widget::VerifyIdentity.user_hash(project: project, user_id: "42")
    embed(identity: { "userId" => "42", "name" => "Ada", "userHash" => user_hash })

    within_frame(widget.find(".panel iframe")) do
      expect(page).to have_text("Hi Ada")
      fill_in "Ask a question", with: "shop"
      click_button "Send"
      expect(page).to have_link("Browsing the shop")
    end
    expect(project.conversations.last).to have_attributes(external_user_id: "42", identity_verified: true)
  end

  it "suggests an article restricted to the role the host signed into the user hash" do
    exhibitor = create(:role, project: project, name: "Exhibitor")
    create(:article, :published, project: project, title: "Collecting exhibitor badges", audience: :restricted, roles: [ exhibitor ])
    user_hash = Widget::VerifyIdentity.user_hash(project: project, user_id: "42", roles: [ "exhibitor" ])
    embed(identity: { "userId" => "42", "name" => "Ada", "roles" => [ "exhibitor" ], "userHash" => user_hash })

    within_frame(widget.find(".panel iframe")) do
      fill_in "Ask a question", with: "badges"
      click_button "Send"
      expect(page).to have_link("Collecting exhibitor badges")
    end
  end
end
