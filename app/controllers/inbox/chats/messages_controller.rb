module Inbox
  module Chats
    # A reply to the visitor, or (kind=note) an internal note only the team sees. Anyone can add a
    # note; only the assignee (or anyone, while it's unassigned) can reply, and replying to an
    # unassigned chat assigns it to you.
    class MessagesController < BaseController
      def create
        note = params[:kind] == "note"
        body = params.expect(message: [ :body ])[:body].to_s
        if body.strip.empty?
          back(alert: "Write something first.")
        elsif !note && !@chat.repliable_by?(current_teammate)
          back(alert: locked_reason)
        else
          @chat.post!(author: note ? "note" : "teammate", body: body, teammate: current_teammate)
          back
        end
      end
    end
  end
end
