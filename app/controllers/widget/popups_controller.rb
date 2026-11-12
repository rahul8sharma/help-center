module Widget
  # The popup page loader.js opens in a hidden iframe on every page view of the host
  # site. It shows the popup that's due (Widget::ShowPopup) or nothing, and its script
  # (widget_popup.js) tells the loader which, how tall it is, and when it's closed.
  class PopupsController < BaseController
    layout "widget_popup"
    # Generous, as the loader asks on every host page view and a venue may share one address,
    # but it caps how fast anyone can inflate the view counts.
    rate_limit to: 120, within: 1.minute, with: -> { head :too_many_requests }

    def show
      @popup = ShowPopup.call(project: @project, session: @widget_session) if @project.enabled?
    end

    private

    # A disabled project shows no popups, rather than the widget's "unavailable" page.
    def set_project
      @project = Project.find_by!(widget_key: params[:widget_key])
    end
  end
end
