module Inbox
  module Chats
    # Assigns the chat (POST, teammate_id; yourself by default) or unassigns it (DELETE). Only while
    # it's unassigned or yours: once someone has it, nobody else can take it.
    class AssignmentsController < BaseController
      def create
        teammate = params[:teammate_id].present? ? Teammate.find(params[:teammate_id]) : current_teammate
        if @chat.assign!(to: teammate, by: current_teammate)
          back(notice: teammate == current_teammate ? "It's yours. Nobody else can reply now." : "Assigned to #{teammate.name}.")
        else
          @chat.reload
          back(alert: @chat.assignee == teammate ? "It's already #{teammate == current_teammate ? "yours" : teammate.name + "'s"}." : locked_reason)
        end
      end

      def destroy
        if @chat.assign!(to: nil, by: current_teammate)
          back(notice: "Unassigned. Anyone can pick it up.")
        else
          back(alert: @chat.assignee ? locked_reason : "It isn't assigned.")
        end
      end
    end
  end
end
