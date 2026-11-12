require "rails_helper"

RSpec.describe "Copying a project" do
  let!(:project) { create(:project, name: "OneView") }

  before { create(:article, :published, project: project, title: "Paying") }

  it "edits the copy in a modal before creating it" do
    visit root_path
    within("tr", text: "OneView") { click_link "Copy" }

    within "dialog[open]" do
      expect(page).to have_field("Name", with: "OneView (copy)")
      fill_in "Name", with: "OneView EU"
      uncheck "Support"
      click_button "Create copy"
    end

    expect(page).to have_text("OneView copied.")
    expect(page).to have_css("aside h1", text: "OneView EU")
    expect(page).to have_css("ul[aria-label='Widget tabs'] li", count: 3)
    expect(page).to have_no_css("ul[aria-label='Widget tabs'] li", text: "Support")
    expect(Project.find_by!(slug: "oneview-eu").articles.pluck(:title)).to eq([ "Paying" ])
  end

  it "closes the modal on Cancel, and opens it again" do
    visit root_path
    within("tr", text: "OneView") { click_link "Copy" }
    within("dialog[open]") { click_button "Cancel" }
    expect(page).to have_no_css("dialog")

    within("tr", text: "OneView") { click_link "Copy" }
    expect(page).to have_css("dialog[open]", text: "Copy OneView")
    expect(Project.count).to eq(1)
  end
end
