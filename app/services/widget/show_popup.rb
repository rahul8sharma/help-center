module Widget
  # Picks the popup to show this widget visitor on the page they've just opened, if any,
  # and counts the view: the newest live popup for their roles that they haven't yet
  # been shown as often as it allows. One popup per page view.
  class ShowPopup < ApplicationService
    def initialize(project:, session:, clock: Time)
      @project = project
      @session = session
      @clock = clock
    end

    def call
      now = @clock.current
      popup = @project.popups.live(now).visible_to(@session.roles).due_for(@session.viewer_key).newest_first.first
      PopupView.record(popup: popup, viewer: @session.viewer_key, at: now) if popup
      popup
    end
  end
end
