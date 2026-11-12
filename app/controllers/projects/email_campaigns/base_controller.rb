module Projects
  module EmailCampaigns
    # Everything nested under one email.
    class BaseController < Projects::BaseController
      before_action { @campaign = @project.email_campaigns.find(params[:email_campaign_id]) }

      private

      def back_to_campaign(**flash) = redirect_to(project_email_campaign_path(@project, @campaign), **flash)
    end
  end
end
