require "rails_helper"

RSpec.describe "Publishing an article" do
  let(:editor) { create(:user) }
  let!(:project) { create(:project, name: "OneView") }

  it "goes from draft to the public site, search and feedback" do
    create(:collection, project: project, name: "Shipping")
    sign_in editor

    click_link "OneView"
    click_link "New article"
    fill_in "Title", with: "Downloading your bill of lading"
    fill_in "Summary", with: "Get the PDF for your freight."
    select "Shipping", from: "Collection"
    find("trix-editor").click.set("Open Bill of Lading and press Download PDF.")
    fill_in "Suggest on these pages", with: "/v2/bill_of_lading*"
    click_button "Create Article"

    expect(page).to have_text("Article saved as a draft.")
    click_button "Publish"
    expect(page).to have_text("Article published.")

    visit help_center_project_path(project.slug)
    expect(page).to have_link("Shipping")

    fill_in "Search articles", with: "download lading"
    click_button "Search"
    expect(page).to have_css("mark", text: "Download")

    click_link "Downloading your bill of lading"
    expect(page).to have_text("Open Bill of Lading and press Download PDF.")

    click_button "😃"
    expect(page).to have_text("Thanks for your feedback!")
    expect(project.articles.last.feedbacks.last).to be_happy
  end
end
