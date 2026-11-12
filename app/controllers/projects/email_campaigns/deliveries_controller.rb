module Projects
  module EmailCampaigns
    # "Send now".
    class DeliveriesController < BaseController
      def create
        if !@campaign.editable?
          back_to_campaign(alert: "This email has already been sent.")
        elsif @campaign.invalid?
          redirect_to edit_project_email_campaign_path(@project, @campaign), alert: "Fix this before sending: #{@campaign.errors.full_messages.to_sentence}."
        elsif (count = @campaign.recipients.count).zero?
          back_to_campaign(alert: "Nobody to send it to: no contact in its audience has an email address and is subscribed.")
        elsif @campaign.send_now!
          back_to_campaign(notice: "Sending to #{helpers.pluralize(count, "person", plural: "people")}.")
        else
          back_to_campaign(alert: "This email has already been sent.")
        end
      end
    end
  end
end
