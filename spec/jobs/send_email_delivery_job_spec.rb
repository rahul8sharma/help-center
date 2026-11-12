require "rails_helper"

RSpec.describe SendEmailDeliveryJob do
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }
  let(:campaign) { create(:email_campaign, :sent, subject: "Hi {{first_name}}") }
  let(:contact) { create(:contact, project: campaign.project, name: "Ada Lovelace", email: "ada@example.com") }
  let(:delivery) { create(:email_delivery, email_campaign: campaign, contact: contact) }

  before { ActionMailer::Base.deliveries.clear }

  # The mailer, made to fail as a mail server can.
  def mailer_raises(error)
    message = instance_double(ActionMailer::MessageDelivery)
    allow(message).to receive(:deliver_now).and_raise(error)
    allow(EmailCampaignMailer).to receive(:with).and_return(double("parameterized mailer", campaign: message))
  end

  def smtp_error(klass, reply) = klass.new(Net::SMTP::Response.parse(reply))

  it "is queued on the default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end

  it "sends the email and marks it sent", :aggregate_failures do
    described_class.perform_now(delivery, now:)

    mail = ActionMailer::Base.deliveries.sole
    expect(mail.to).to eq([ "ada@example.com" ])
    expect(mail.subject).to eq("Hi Ada")
    expect(delivery.reload).to have_attributes(status: "sent", sent_at: now, error: nil)
  end

  it "uses the current time by default" do
    travel_to(now) { described_class.perform_now(delivery) }

    expect(delivery.reload.sent_at).to eq(now)
  end

  it "does nothing for a delivery that isn't pending", :aggregate_failures do
    [ create(:email_delivery, :sent, email_campaign: campaign, sent_at: now - 1.day), create(:email_delivery, :failed, email_campaign: campaign) ]
      .each do |done|
        expect { described_class.perform_now(done, now:) }.not_to change { done.reload.attributes }
      end
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "fails a delivery whose contact was deleted", :aggregate_failures do
    delivery.contact.destroy!
    described_class.perform_now(delivery.reload, now:)

    expect(delivery.reload).to have_attributes(status: "failed", error: "The contact was deleted before it was sent.")
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "fails a delivery whose contact unsubscribed", :aggregate_failures do
    contact.update!(unsubscribed_at: now)
    described_class.perform_now(delivery, now:)

    expect(delivery.reload).to have_attributes(status: "failed", error: "The contact unsubscribed before it was sent.")
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  [ [ Net::SMTPFatalError, "550 No such user" ], [ Net::SMTPSyntaxError, "501 Bad address syntax" ] ].each do |klass, reply|
    it "fails the delivery, without retrying, when the mail server refuses it (#{klass})", :aggregate_failures do
      mailer_raises(smtp_error(klass, reply))
      described_class.perform_later(delivery)
      perform_enqueued_jobs

      expect(delivery.reload).to have_attributes(status: "failed", error: reply)
      expect(enqueued_jobs).to be_empty
    end
  end

  it "retries a mail server hiccup later", :aggregate_failures do
    mailer_raises(Net::ReadTimeout.new("smtp"))
    described_class.perform_now(delivery)

    expect(delivery.reload).to be_pending
    expect(described_class).to have_been_enqueued.with(delivery)
  end

  it "fails the delivery once its retries run out", :aggregate_failures do
    mailer_raises(smtp_error(Net::SMTPServerBusy, "421 Try again later"))
    perform_enqueued_jobs { described_class.perform_later(delivery) }

    expect(EmailCampaignMailer).to have_received(:with).exactly(5).times
    expect(delivery.reload).to have_attributes(status: "failed", error: "421 Try again later")
  end

  it "is dropped when its email was deleted" do
    described_class.perform_later(delivery)
    campaign.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
  end
end
