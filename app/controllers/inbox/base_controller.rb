module Inbox
  # The Inbox: the support team's chats with widget visitors, across every project. There is no login
  # yet, so like the rest of the staff area it's open to anyone who can reach the server; the teammate
  # acting is the one picked in the header's "You are" switcher (a signed cookie), else the placeholder
  # staff person (Actor.staff), else the first.
  class BaseController < ApplicationController
    include AuditActor

    layout "inbox"
    before_action :set_current_teammate
    helper_method :current_teammate

    private

    attr_reader :current_teammate

    def set_current_teammate
      @current_teammate = Teammate.find_by(id: cookies.signed[:teammate_id]) || Teammate.find_by(email: Actor.staff.email) || Teammate.ordered.first
      return redirect_to(new_inbox_teammate_path, notice: "Add yourself as a teammate to start answering chats.") unless @current_teammate

      @current_teammate.record_activity!
    end
  end
end
