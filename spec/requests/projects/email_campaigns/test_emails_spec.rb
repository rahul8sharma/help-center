require "rails_helper"

RSpec.describe "Sending a test email" do
  let(:project) { create(:project, name: "OneView") }
  let(:campaign) { create(:email_campaign, project: project, subject: %(Hi {{first_name | fallback: "there"}})) }
  let(:contact) { create(:contact, project: project, name: "Ada Lovelace") }

  def send_test(**params) = post(project_email_campaign_test_email_path(project, campaign), params:)

  it "queues the email to the address, as the chosen contact gets it", :aggregate_failures do
    expect { send_test(to: " staff@example.com ", contact_id: contact.id) }
      .to have_enqueued_mail(EmailCampaignMailer, :preview)
      .with(params: { campaign: campaign, contact_id: contact.id, to: "staff@example.com", test: true }, args: [])

    expect(response).to redirect_to(project_email_campaign_path(project, campaign))
    expect(flash[:notice]).to eq("Test email sent to staff@example.com, as Ada Lovelace would get it.")
  end

  it "sends it as the sample contact when none is chosen", :aggregate_failures do
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { send_test(to: "staff@example.com", contact_id: "") }

    expect(flash[:notice]).to eq("Test email sent to staff@example.com, as Alex Morgan would get it.")
    mail = ActionMailer::Base.deliveries.sole
    expect(mail.to).to eq([ "staff@example.com" ])
    expect(mail.subject).to eq("[Test] Hi Alex")
  end

  it "needs a valid address", :aggregate_failures do
    [ nil, "", "not an address" ].each do |to|
      expect { send_test(to: to) }.not_to have_enqueued_mail
      expect(flash[:alert]).to eq("Enter an email address to send the test to.")
    end
  end

  it "is limited, so the open staff area can't be used to send mail anywhere", :aggregate_failures do
    allow(Projects::EmailCampaigns::TestEmailsController.cache_store).to receive(:increment).and_return(11)

    expect { send_test(to: "staff@example.com") }.not_to have_enqueued_mail
    expect(response).to redirect_to(project_email_campaign_path(project, campaign))
    expect(flash[:alert]).to eq("That's a lot of test emails. Try again in a minute.")
  end
end
