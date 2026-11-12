# Sends one EmailDelivery, unless the contact unsubscribed or was deleted since the email
# went out. Mail server hiccups are retried; a refusal marks the delivery failed.
class SendEmailDeliveryJob < ApplicationJob
  RETRYABLE = [ Net::OpenTimeout, Net::ReadTimeout, Net::SMTPServerBusy, Errno::ECONNREFUSED, Errno::ECONNRESET ].freeze

  queue_as :default
  retry_on(*RETRYABLE, wait: :polynomially_longer, attempts: 5) { |job, error| job.arguments.first.fail!(error.message) }
  discard_on(Net::SMTPFatalError, Net::SMTPSyntaxError) { |job, error| job.arguments.first.fail!(error.message) }
  discard_on ActiveJob::DeserializationError # its email was deleted

  def perform(delivery, now: Time.current)
    return unless delivery.pending?
    return delivery.fail!("The contact was deleted before it was sent.") unless delivery.contact
    return delivery.fail!("The contact unsubscribed before it was sent.") unless delivery.contact.subscribed?

    EmailCampaignMailer.with(delivery:).campaign.deliver_now
    delivery.update!(status: :sent, sent_at: now)
  end
end
