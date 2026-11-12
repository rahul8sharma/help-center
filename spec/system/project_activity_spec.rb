require "rails_helper"

RSpec.describe "Project activity" do
  let(:project) { create(:project, name: "OneView") }

  it "credits a staff change to the placeholder person and shows what changed", :aggregate_failures do
    exhibitor = create(:role, project: project, name: "Exhibitor")
    article = create(:article, project: project, title: "Collecting badges")

    visit edit_project_article_path(project, article)
    select "Published", from: "Status"
    choose "Specific roles"
    check "Exhibitor"
    click_button "Update Article"
    expect(page).to have_text("Collecting badges")

    click_link "Activity"
    entry = find("li", text: "updated article")
    expect(entry).to have_text("Rahul Sharma (rahul.sharma@saksoft.com) updated article “Collecting badges”")

    entry.find("summary", text: /changes?/).click
    expect(entry).to have_text("Status")
    expect(entry).to have_text("draft → published")
    expect(entry).to have_text("Roles")
    expect(entry).to have_text(exhibitor.key)
  end
end
