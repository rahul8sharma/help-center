module Widget
  # Picks the NPS survey to ask this widget visitor on the page they've just opened, if any,
  # and counts the view: the newest live survey for their roles that they haven't answered
  # and haven't yet been shown as often as it allows. Widget::PopupsController asks only
  # when no popup is due, so a page never shows both.
  class ShowSurvey < ApplicationService
    def initialize(project:, session:, clock: Time)
      @project = project
      @session = session
      @clock = clock
    end

    def call
      now = @clock.current
      viewer = @session.viewer_key
      survey = @project.nps_surveys.live(now).visible_to(@session.roles).due_for(viewer).unanswered_by(viewer).newest_first.first
      NpsSurveyView.record(survey, viewer: viewer, at: now) if survey
      survey
    end
  end
end
