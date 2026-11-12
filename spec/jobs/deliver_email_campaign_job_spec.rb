require "rails_helper"

RSpec.describe DeliverEmailCampaignJob do
  let(:project) { create(:project) }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }
  let!(:contact) { create(:contact, project: project) }

  def scheduled_for(at) = travel_to(now - 1.day) { create(:email_campaign, :scheduled, project: project, scheduled_at: at) }

  it "is queued on the default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end

  it "sends a scheduled email whose time has come", :aggregate_failures do
    campaign = scheduled_for(now)
    described_class.perform_now(campaign, now:)

    expect(campaign.reload).to have_attributes(status: "sent", sent_at: now, scheduled_at: nil)
    expect(campaign.deliveries.sole.contact).to eq(contact)
    expect(SendEmailDeliveryJob).to have_been_enqueued.with(campaign.deliveries.sole)
  end

  it "leaves a scheduled email that was moved later", :aggregate_failures do
    campaign = scheduled_for(now + 1.hour)
    described_class.perform_now(campaign, now:)

    expect(campaign.reload).to have_attributes(status: "scheduled", scheduled_at: now + 1.hour)
    expect(EmailDelivery.count).to eq(0)
  end

  it "leaves a draft (an email unscheduled since)", :aggregate_failures do
    campaign = create(:email_campaign, project: project)
    described_class.perform_now(campaign, now:)

    expect(campaign.reload).to be_draft
    expect(EmailDelivery.count).to eq(0)
  end

  it "delivers an email sent now (already sending)" do
    campaign = create(:email_campaign, :sending, project: project)
    described_class.perform_now(campaign, now:)

    expect(campaign.reload).to have_attributes(status: "sent", sent_at: now)
  end

  it "leaves an email already sent", :aggregate_failures do
    campaign = create(:email_campaign, :sent, project: project, sent_at: now - 1.day)
    described_class.perform_now(campaign, now:)

    expect(campaign.reload.sent_at).to eq(now - 1.day)
    expect(EmailDelivery.count).to eq(0)
  end

  it "uses the current time by default" do
    campaign = scheduled_for(now)
    travel_to(now) { described_class.perform_now(campaign) }

    expect(campaign.reload).to be_sent
  end

  it "is dropped when the email was deleted before its time" do
    campaign = scheduled_for(now)
    described_class.perform_later(campaign)
    campaign.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
  end
end
