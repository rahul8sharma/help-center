module Api
  module V1
    module NpsSurveys
      # GET /api/v1/nps_surveys/:nps_survey_id/responses: a page of a survey's answers, newest first.
      #   group=detractor|passive|promoter, comments=1 (only answers with a comment)
      class ResponsesController < BaseController
        def index
          survey = @project.nps_surveys.find(params[:nps_survey_id])
          responses = survey.responses.newest_first
          responses = responses.in_group(params[:group]) if NpsSurvey::GROUPS.key?(params[:group])
          responses = responses.with_comment if params[:comments] == "1"
          render_page(responses) { |response| NpsResponseSerializer.call(response) }
        end
      end
    end
  end
end
