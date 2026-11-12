module EmailDeliveries
  # A link in an email: counts the click and goes on to the link. The link is signed by the
  # mailer for this delivery only, so this can't be used to send people anywhere else.
  class ClicksController < BaseController
    def show
      url = EmailDelivery.link_verifier.verified(params[:url].to_s, purpose: @delivery.link_purpose) or raise ActiveRecord::RecordNotFound
      @delivery.record_click!
      redirect_to url, allow_other_host: true
    end
  end
end
