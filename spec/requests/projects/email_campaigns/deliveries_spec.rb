require "rails_helper"

RSpec.describe "Sending an email now" do
  let(:project) { create(:project, name: "OneView") }
  let(:campaign) { create(:email_campaign, project: project) }

  def send_now = post(project_email_campaign_delivery_path(project, campaign))

  it "sends it to its recipients", :aggregate_failures do
    create_list(:contact, 2, project: project)
    send_now

    expect(response).to redirect_to(project_email_campaign_path(project, campaign))
    expect(flash[:notice]).to eq("Sending to 2 people.")
    expect(campaign.reload).to be_sending
    expect(DeliverEmailCampaignJob).to have_been_enqueued.with(campaign)
  end

  it "counts one person" do
    create(:contact, project: project)
    send_now

    expect(flash[:notice]).to eq("Sending to 1 person.")
  end

  it "won't send an email already sent", :aggregate_failures do
    create(:contact, project: project)
    campaign.update_columns(status: "sent", sent_at: Time.current)
    send_now

    expect(response).to redirect_to(project_email_campaign_path(project, campaign))
    expect(flash[:alert]).to eq("This email has already been sent.")
    expect(DeliverEmailCampaignJob).not_to have_been_enqueued
  end

  it "sends an invalid email back to the form", :aggregate_failures do
    create(:contact, project: project)
    campaign.update_columns(subject: "Hi {{frist_name}}")
    send_now

    expect(response).to redirect_to(edit_project_email_campaign_path(project, campaign))
    expect(flash[:alert]).to eq("Fix this before sending: Subject uses {{frist_name}}, which isn't a variable.")
    expect(campaign.reload).to be_draft
  end

  it "won't send to nobody", :aggregate_failures do
    create(:contact, :unsubscribed, project: project)
    send_now

    expect(flash[:alert]).to eq("Nobody to send it to: no contact in its audience has an email address and is subscribed.")
    expect(campaign.reload).to be_draft
  end

  it "says it already went when its schedule got there first", :aggregate_failures do
    create(:contact, project: project)
    # Another sender (the scheduled job) starts it between the checks and this one's send.
    allow_any_instance_of(EmailCampaign).to receive(:send_now!).and_wrap_original do |send_now, *args|
      EmailCampaign.find(send_now.receiver.id).start_sending!
      send_now.call(*args)
    end
    send_now

    expect(flash[:alert]).to eq("This email has already been sent.")
    expect(DeliverEmailCampaignJob).not_to have_been_enqueued
  end

  it "is a 404 for another project's email" do
    post project_email_campaign_delivery_path(project, create(:email_campaign))

    expect(response).to have_http_status(:not_found)
  end
end
