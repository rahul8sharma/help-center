module EmailDeliveries
  # The email's Unsubscribe link: a page that asks, then unsubscribes the contact from all of
  # the project's emails. Mail apps' one-click unsubscribe (the List-Unsubscribe-Post header)
  # POSTs here directly.
  class UnsubscribesController < BaseController
    layout "email_page"

    def show
      @project = @delivery.email_campaign.project
    end

    def create
      @delivery.unsubscribe!
      @project = @delivery.email_campaign.project
      render :show
    end
  end
end
