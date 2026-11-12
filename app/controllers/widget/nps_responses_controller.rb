module Widget
  # Answers to an NPS survey, inside the popup iframe: POST the score (saved at once, so a
  # visitor who closes the card still counts), then PATCH the follow-up comment. Each step
  # renders the next card (follow-up question, then thanks), which widget_popup.js resizes.
  class NpsResponsesController < BaseController
    layout "widget_popup"
    rate_limit to: 20, within: 1.minute, with: -> { head :too_many_requests }

    before_action :set_survey

    def create
      @response = @survey.responses.find_or_initialize_by(viewer: @widget_session.viewer_key)
      @response.assign_attributes(score: params[:score], page_url: page_path, **respondent)
      if @response.save
        render @survey.follow_up_for(@response.score) ? :follow_up : :thanks
      else
        render "widget/popups/show", status: :unprocessable_content
      end
    end

    def update
      @response = @survey.responses.find_by!(viewer: @widget_session.viewer_key)
      if @response.update(comment: params[:comment])
        render :thanks
      else
        render :follow_up, status: :unprocessable_content
      end
    end

    private

    # Only surveys this visitor may be asked: live, and for their roles.
    def set_survey
      @survey = @project.nps_surveys.live.visible_to(@widget_session.roles).find(params[:nps_survey_id])
    end

    def respondent
      { external_user_id: (@widget_session.user_id if @widget_session.verified?), user_name: @widget_session.name, user_email: @widget_session.email }
    end
  end
end
