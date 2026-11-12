module Inbox
  # Active or Away. While every teammate is away (or hasn't had the Inbox open lately), the widget
  # tells visitors the team will reply by email.
  class AvailabilitiesController < BaseController
    def update
      current_teammate.update!(away: params[:away] == "1")
      redirect_back_or_to inbox_root_path, status: :see_other
    end
  end
end
