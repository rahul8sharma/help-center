module Projects
  module Popups
    # Switches a popup on (create) or off (destroy). Only `active` changes, so the rest of the popup isn't
    # re-validated: a popup whose roles were all deleted (restricted, hidden) can still be switched.
    class ActivationsController < Projects::BaseController
      before_action { @popup = @project.popups.find(params[:popup_id]) }

      def create
        @popup.active = true
        @popup.save!(validate: false)
        redirect_back_or_to project_popup_path(@project, @popup), notice: "“#{@popup.title}” is active."
      end

      def destroy
        @popup.active = false
        @popup.save!(validate: false)
        redirect_back_or_to project_popup_path(@project, @popup), notice: "“#{@popup.title}” is inactive.", status: :see_other
      end
    end
  end
end
