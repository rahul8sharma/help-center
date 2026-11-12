require "csv"

module Projects
  module NpsSurveys
    # A survey's Responses tab: every answer, newest first, filterable by group and to those
    # with a comment, and downloadable as CSV.
    class ResponsesController < Projects::BaseController
      PER_PAGE = 20
      CSV_COLUMNS = [ "Time (UTC)", "Score", "Group", "Comment", "Name", "Email", "User ID", "Page" ].freeze

      before_action { @survey = @project.nps_surveys.find(params[:nps_survey_id]) }

      def index
        responses = filtered_responses
        respond_to do |format|
          format.html do
            @pagination = Pagination.new(responses, page: params[:page], per_page: PER_PAGE)
            @responses = @pagination.records
          end
          format.csv { send_data to_csv(responses), filename: "#{@survey.name.parameterize}-responses-#{Date.current.iso8601}.csv", type: :csv }
        end
      end

      private

      def filtered_responses
        responses = @survey.responses.newest_first
        responses = responses.in_group(params[:group]) if NpsSurvey::GROUPS.key?(params[:group])
        params[:comments] == "1" ? responses.with_comment : responses
      end

      def to_csv(responses)
        CSV.generate do |csv|
          csv << CSV_COLUMNS
          responses.find_each(order: :desc) do |response|
            csv << [ response.created_at.utc.iso8601, response.score, response.group, response.comment, response.user_name,
                     response.user_email, response.external_user_id, response.page_url ].map { |cell| spreadsheet_safe(cell) }
          end
        end
      end

      # Spreadsheets run a cell that starts with = + - or @ as a formula; visitors' words must stay text.
      def spreadsheet_safe(cell) = cell.is_a?(String) && cell.start_with?("=", "+", "-", "@") ? "'#{cell}" : cell
    end
  end
end
