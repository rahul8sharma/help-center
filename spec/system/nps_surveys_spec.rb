require "rails_helper"

RSpec.describe "NPS surveys" do
  let(:project) { create(:project, name: "OneView") }

  describe "on the host site" do
    before { project.update!(allowed_origins: [ Capybara.current_session.server.base_url ]) }

    def visit_host_page
      user_hash = Widget::VerifyIdentity.user_hash(project: project, user_id: "42")
      visit projects_path
      page.execute_script(<<~JS, project.widget_key, { "userId" => "42", "name" => "Ada", "userHash" => user_hash })
        window.HelpCenter = function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
        HelpCenter("identify", arguments[1]);
        var script = document.createElement("script");
        script.src = "/widget/v1/loader.js";
        script.dataset.key = arguments[0];
        document.body.appendChild(script);
      JS
    end

    def widget = find("#help-center-widget").shadow_root

    it "asks in a corner card, takes the score, the follow-up and thanks, then never asks again", :aggregate_failures do
      survey = create(:nps_survey, :active, project: project, question: "Would you recommend OneView?",
                                            passive_follow_up: "What would make it a 10?", thank_you_message: "Thanks, Ada!")
      visit_host_page

      expect(widget).to have_css(".popup-layer.corner.visible")
      within_frame(widget.find(".popup-layer iframe")) do
        expect(page).to have_text("Would you recommend OneView?")
        click_button "8"
        fill_in "What would make it a 10?", with: "Faster freight booking."
        click_button "Send"
        expect(page).to have_text("Thanks, Ada!")
      end
      expect(widget).to have_no_css(".popup-layer", wait: 6)
      expect(survey.responses.sole).to have_attributes(score: 8, comment: "Faster freight booking.", external_user_id: "42", user_name: "Ada")

      visit_host_page
      expect(widget).to have_css(".launcher")
      expect(widget).to have_no_css(".popup-layer")
    end

    it "shows a due popup first, and the survey on a later page", :aggregate_failures do
      create(:nps_survey, :active, project: project, question: "Would you recommend OneView?")
      create(:popup, :active, project: project, title: "Booth photos are due")

      visit_host_page
      expect(widget).to have_css(".popup-layer.visible:not(.corner)[aria-label='Booth photos are due']")
      within_frame(widget.find(".popup-layer iframe")) { find("button[aria-label=Close]").click }

      visit_host_page
      expect(widget).to have_css(".popup-layer.corner.visible")
    end
  end

  it "creates a survey from the defaults, previewing each step live", :aggregate_failures do
    visit project_nps_surveys_path(project)
    click_link "New survey"

    preview = find("section", text: "Live preview")
    expect(preview).to have_text("How likely are you to recommend OneView to a friend or colleague?")

    fill_in "Question", with: "Would you recommend OneView to another exhibitor?"
    expect(preview).to have_text("Would you recommend OneView to another exhibitor?")

    fill_in "Detractors (0–6)", with: "What should we fix first?"
    expect(preview).to have_text("What should we fix first?")
    expect(preview).to have_no_text("Would you recommend OneView to another exhibitor?")

    check "Active"
    click_button "Create survey"
    expect(page).to have_text("Survey created and active.")
    expect(page).to have_text("No answers yet")
    expect(project.nps_surveys.sole).to have_attributes(detractor_follow_up: "What should we fix first?", active: true)
  end
end
