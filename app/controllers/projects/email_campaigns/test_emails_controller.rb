module Projects
  module EmailCampaigns
    # "Send a test": the email to one address, as a chosen contact (or the sample) would get it,
    # with [Test] in the subject. Limited, since the staff area has no login yet.
    class TestEmailsController < BaseController
      rate_limit to: 10, within: 1.minute, with: -> { back_to_campaign(alert: "That's a lot of test emails. Try again in a minute.") }

      def create
        to = params[:to].to_s.strip
        return back_to_campaign(alert: "Enter an email address to send the test to.") unless to.match?(URI::MailTo::EMAIL_REGEXP)

        contact = EmailPreview.contact_for(@project, params[:contact_id])
        EmailCampaignMailer.with(campaign: @campaign, contact_id: contact.id, to:, test: true).preview.deliver_later
        back_to_campaign(notice: "Test email sent to #{to}, as #{contact.display_name} would get it.")
      end
    end
  end
end
