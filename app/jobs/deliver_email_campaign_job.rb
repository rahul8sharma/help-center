# Sends an EmailCampaign: one sent now (already sending), or one whose schedule has come.
# A scheduled email that was moved later or unscheduled is left alone; its new schedule has a job of its own.
class DeliverEmailCampaignJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError # deleted before its time

  def perform(campaign, now: Time.current)
    campaign.start_sending! if campaign.scheduled? && campaign.scheduled_at <= now
    campaign.deliver!(now:) if campaign.sending?
  end
end
