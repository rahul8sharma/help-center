require "rails_helper"

RSpec.describe "Publishing an article" do
  let!(:project) { create(:project, name: "OneView") }

  it "goes from draft to an answer in the widget" do
    create(:collection, project: project, name: "Shipping")

    visit root_path
    click_link "OneView"
    within("nav", text: "Overview") { click_link "Articles" }
    click_link "New article"
    fill_in "Title", with: "Downloading your bill of lading"
    fill_in "Summary", with: "Get the PDF for your freight."
    select "Shipping", from: "Collection"
    find("trix-editor").click.set("Open Bill of Lading and press Download PDF.")
    click_button "Create Article"

    expect(page).to have_text("Article saved as a draft.")
    click_button "Publish"
    expect(page).to have_text("Article published.")

    visit widget_home_path(project.widget_key)
    click_link "Articles"
    find("summary", text: "Shipping").click
    expect(page).to have_link("Downloading your bill of lading")

    click_link "Home"
    fill_in "Ask a question", with: "how do I download the bill of lading"
    click_button "Send"
    click_link "Downloading your bill of lading"
    expect(page).to have_text("Open Bill of Lading and press Download PDF.")

    click_button "😃"
    expect(page).to have_text("Thanks for your feedback!")
    expect(project.articles.sole.feedbacks.sole).to be_happy
  end
end
