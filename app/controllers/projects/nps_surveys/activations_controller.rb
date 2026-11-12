module Projects
  module NpsSurveys
    # Switches a survey on (create) or off (destroy). Only `active` changes, so the rest isn't
    # re-validated: a survey whose roles were all deleted can still be switched.
    class ActivationsController < Projects::BaseController
      before_action { @survey = @project.nps_surveys.find(params[:nps_survey_id]) }

      def create
        @survey.active = true
        @survey.save!(validate: false)
        redirect_back_or_to project_nps_survey_path(@project, @survey), notice: "“#{@survey.name}” is active."
      end

      def destroy
        @survey.active = false
        @survey.save!(validate: false)
        redirect_back_or_to project_nps_survey_path(@project, @survey), notice: "“#{@survey.name}” is inactive.", status: :see_other
      end
    end
  end
end
