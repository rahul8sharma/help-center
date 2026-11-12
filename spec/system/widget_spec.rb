require "rails_helper"

RSpec.describe "The widget" do
  let(:project) { create(:project, name: "OneView") }

  before do
    create(:article, :published, project: project, title: "Downloading your bill of lading",
      body: "<p>Press Download PDF on the bill of lading page.</p>")
    visit widget_home_path(project.widget_key, visitor: WidgetHelpers::VISITOR, path: "/v2/orders")
  end

  def ask(question)
    fill_in "Ask a question", with: question
    click_button "Send"
  end

  it "answers, and hands over to the team when the answer didn't help" do
    ask "how do I download bill of lading"

    expect(page).to have_link("Downloading your bill of lading")
    expect(page).to have_text("Did that help?")

    click_link "No, chat with the team"
    expect(page).to have_field("How can we help?", with: "how do I download bill of lading")
    fill_in "Your name", with: "Ada"
    fill_in "Your email", with: "ada@example.com"
    fill_in "How can we help?", with: "The PDF is blank."
    click_button "Start chat"

    expect(page).to have_text("The PDF is blank.")
    aggregate_failures do
      expect(project.chats.last).to have_attributes(name: "Ada", email: "ada@example.com", page_url: "/v2/orders", status: "open")
      expect(page).to have_field("Your message")
    end
  end

  it "keeps the thread going and resolves it" do
    ask "bill of lading"
    expect(page).to have_text("Did that help?")

    fill_in "Your question", with: "download"
    click_button "Send"
    expect(page).to have_css("[data-role=visitor]", count: 2)
    expect(page).to have_css("#resolution_prompt", count: 1)

    click_button "Yes, thanks"
    expect(page).to have_text("glad that helped")
    expect(page).to have_no_css("#resolution_prompt")
    expect(project.conversations.last).to be_resolved
  end

  it "reads an article and records feedback" do
    ask "bill of lading"
    click_link "Downloading your bill of lading"

    expect(page).to have_text("Press Download PDF")
    click_button "😐"
    expect(page).to have_text("Thanks for your feedback!")
  end
end
