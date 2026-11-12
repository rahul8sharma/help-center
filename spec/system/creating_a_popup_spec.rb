require "rails_helper"

RSpec.describe "Creating a popup" do
  let(:project) { create(:project, name: "OneView") }

  it "shows the role list and the view limit only when they apply, and saves both", :aggregate_failures do
    create(:role, project: project, name: "Exhibitor")
    visit project_popups_path(project)
    click_link "New popup"

    fill_in "Title", with: "Booth photos are due"
    find("trix-editor").click.set("Upload them by Friday.")
    expect(page).to have_no_field("Exhibitor")
    expect(page).to have_no_field("Up to")

    choose "Specific roles"
    check "Exhibitor"
    choose "A set number of times"
    fill_in "Up to", with: "3"
    check "Active"
    click_button "Create Popup"

    expect(page).to have_text("Popup created and active.")
    expect(page).to have_text("Up to 3 times per person")
    expect(project.popups.last).to have_attributes(frequency: "limited", max_views: 3, active: true, roles: [ project.roles.first ])
  end

  it "previews the popup live as it is typed", :aggregate_failures do
    visit new_project_popup_path(project)
    preview = find("section", text: "Live preview")

    expect(preview).to have_css("h1", text: "Your popup title")
    expect(preview).to have_no_text("Questions?")

    fill_in "Title", with: "Booth photos are due"
    find("trix-editor").click.set("Upload them by Friday.")
    fill_in "Footer text", with: "Questions? Ask your account executive."
    fill_in "Link", with: "https://example.com/photos"
    fill_in "Button text", with: "Upload photos"

    expect(preview).to have_css("h1", text: "Booth photos are due")
    expect(preview).to have_text("Upload them by Friday.")
    expect(preview).to have_text("Questions? Ask your account executive.")
    expect(preview).to have_css("span", text: "Upload photos")

    fill_in "Link", with: ""
    fill_in "Footer text", with: ""
    expect(preview).to have_no_text("Upload photos")
  end
end
