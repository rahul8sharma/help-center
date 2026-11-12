module Inbox
  # A ping from an open Inbox tab every minute (chat_live.js), so the teammate counts as online
  # even when nothing happens. set_current_teammate records it.
  class HeartbeatsController < BaseController
    def create = head(:no_content)
  end
end
