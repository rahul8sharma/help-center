module Projects
  module EmailCampaigns
    # Sends an email later (POST, scheduled_at in UTC) or takes it back to a draft (DELETE).
    class SchedulesController < BaseController
      def create
        if !@campaign.editable?
          back_to_campaign(alert: "This email has already been sent.")
        elsif @campaign.invalid?
          redirect_to edit_project_email_campaign_path(@project, @campaign), alert: "Fix this before scheduling: #{@campaign.errors.full_messages.to_sentence}."
        elsif @campaign.schedule!(scheduled_at)
          back_to_campaign(notice: "Scheduled for #{helpers.l(@campaign.scheduled_at, format: :long)} UTC.")
        else
          back_to_campaign(alert: "Couldn't schedule it: #{@campaign.errors.full_messages.to_sentence}.")
        end
      end

      def destroy
        return back_to_campaign(alert: "This email isn't scheduled.") unless @campaign.scheduled?

        @campaign.unschedule!
        back_to_campaign(notice: "Unscheduled. It's a draft again.")
      end

      private

      # nil (so "can't be blank") for an empty or impossible time such as month 13.
      def scheduled_at
        Time.zone.parse(params[:scheduled_at].to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
