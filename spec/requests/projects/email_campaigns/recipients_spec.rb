require "rails_helper"

RSpec.describe "An email's recipients" do
  let(:project) { create(:project, name: "OneView") }
  let(:campaign) { create(:email_campaign, :sent, project: project) }

  def names = css_select("tbody tr td:first-child a, tbody tr td:first-child span.font-medium").map { |cell| cell.text.squish }

  it "says an email that isn't sent has none yet", :aggregate_failures do
    draft = create(:email_campaign, project: project)
    get project_email_campaign_recipients_path(project, draft)

    expect(response).to have_http_status(:ok)
    assert_select "p", text: "Not sent yet"
    assert_select "nav[aria-label=Email] a[aria-current=page]", text: "Recipients"
  end

  it "says when it went to nobody" do
    get project_email_campaign_recipients_path(project, campaign)

    assert_select "p", text: "It went to nobody"
  end

  it "lists each recipient with what they did", :aggregate_failures do
    ada = create(:email_delivery, :clicked, email_campaign: campaign, name: "Ada", email: "ada@example.com", opens_count: 3)
    create(:email_delivery, :failed, email_campaign: campaign, name: nil, email: "bo@example.com", error: "550 No such user")
    gone = create(:email_delivery, :unsubscribed, email_campaign: campaign, name: "Cy", email: "cy@example.com")
    gone.contact.destroy!
    create(:email_delivery, email_campaign: campaign, name: "Di")

    get project_email_campaign_recipients_path(project, campaign)

    expect(names).to eq(%w[Ada bo@example.com Cy Di])
    assert_select "tr", text: /Ada/ do
      assert_select "a[href=?]", project_contact_path(project, ada.contact_id)
      assert_select "p", text: "ada@example.com"
      assert_select ".badge", text: "Sent"
      assert_select "td", text: /ago\s+· 3 times/
    end
    assert_select "tr", text: /bo@example.com/ do
      assert_select ".badge", text: "Failed"
      assert_select "p", text: "550 No such user"
    end
    assert_select "tr", text: /Cy/ do
      assert_select "span", text: "(contact deleted)"
      assert_select "time"
    end
    assert_select "tr", text: /Di/ do
      assert_select ".badge", text: "Sending"
    end
  end

  it "filters by what they did and searches by name or email", :aggregate_failures do
    create(:email_delivery, :opened, email_campaign: campaign, name: "Ada Lovelace", email: "ada@example.com")
    create(:email_delivery, :sent, email_campaign: campaign, name: "Bo", email: "bo@lovelace.example")
    create(:email_delivery, :sent, email_campaign: campaign, name: "Cy", email: "cy@example.com")

    get project_email_campaign_recipients_path(project, campaign, filter: "opened")
    expect(names).to eq([ "Ada Lovelace" ])
    assert_select "a[href=?]", project_email_campaign_recipients_path(project, campaign), text: "Clear"

    get project_email_campaign_recipients_path(project, campaign, q: " LOVELACE ")
    expect(names).to eq([ "Ada Lovelace", "Bo" ])

    get project_email_campaign_recipients_path(project, campaign, q: "%")
    assert_select "p", text: "No recipients match"

    get project_email_campaign_recipients_path(project, campaign, filter: "unknown")
    expect(names.size).to eq(3)
  end

  it "doesn't break on a search that isn't text" do
    get project_email_campaign_recipients_path(project, campaign, q: [ "x" ])

    expect(response).to have_http_status(:ok)
  end

  it "pages, keeping the filters", :aggregate_failures do
    create_list(:email_delivery, Projects::EmailCampaigns::RecipientsController::PER_PAGE + 1, :sent, email_campaign: campaign)
    get project_email_campaign_recipients_path(project, campaign, filter: "", q: "example", page: 2)

    assert_select "tbody tr", count: 1
    assert_select "nav[aria-label=Pagination] a[href=?]", project_email_campaign_recipients_path(project, campaign, q: "example")
  end
end
