module Api
  module V1
    # GET /api/v1/nps_surveys: a page of NPS surveys, newest first, each with its results.
    # GET /api/v1/nps_surveys/:id: one survey and its results.
    class NpsSurveysController < BaseController
      def index
        surveys = @project.nps_surveys.newest_first.includes(:roles)
        render_page(surveys) { |survey| NpsSurveySerializer.call(survey, results: summaries_for(survey)) }
      end

      def show
        survey = @project.nps_surveys.find(params[:id])
        render json: { data: NpsSurveySerializer.call(survey, results: ::NpsSurveys::ResultsQuery.new(survey).call) }
      end

      private

      # Every survey's headline numbers in one pass, rather than a query per survey on the page.
      def summaries_for(survey)
        (@summaries ||= ::NpsSurveys::ResultsQuery.summaries(@project.nps_surveys.to_a)).fetch(survey.id)
      end
    end
  end
end
