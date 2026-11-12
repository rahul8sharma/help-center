module EmailDeliveries
  # The links in a campaign email (EmailCampaignMailer), found by the delivery's secret token.
  # Not ApplicationController: mail apps and their image proxies aren't "modern browsers", and
  # there is no session, so the token is the only credential (and no CSRF token is needed).
  class BaseController < ActionController::Base
    skip_forgery_protection
    before_action :set_delivery

    private

    # No session either: forms get no CSRF token, so the unsubscribe page sets no cookie.
    def protect_against_forgery? = false

    def set_delivery
      @delivery = EmailDelivery.find_by!(token: params[:token].to_s)
    end
  end
end
