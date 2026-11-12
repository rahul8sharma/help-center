module Projects
  # NPS surveys (NpsSurvey): the list with each survey's score, the results page (the
  # Overview tab; NpsSurveys::ResponsesController is the Responses tab) and the form.
  class NpsSurveysController < BaseController
    before_action :set_survey, only: %i[show edit update destroy]

    def index
      @pagination = Pagination.new(@project.nps_surveys.newest_first.includes(:roles), page: params[:page])
      @surveys = @pagination.records
      @results = ::NpsSurveys::ResultsQuery.summaries(@surveys)
      @role_count = @project.roles.count
    end

    def show
      @results = ::NpsSurveys::ResultsQuery.new(@survey).call
    end

    def new
      @survey = NpsSurvey.build_with_defaults(@project)
    end

    def create
      @survey = @project.nps_surveys.new(survey_params)
      if @survey.save
        redirect_to project_nps_survey_path(@project, @survey),
                    notice: @survey.active? ? "Survey created and active." : "Survey created. It's inactive until you activate it."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @survey.update(survey_params)
        redirect_to project_nps_survey_path(@project, @survey), notice: "Survey updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @survey.destroy!
      redirect_to project_nps_surveys_path(@project), notice: "Survey deleted, with its responses.", status: :see_other
    end

    private

    def set_survey
      @survey = @project.nps_surveys.find(params[:id])
    end

    def survey_params
      params.expect(nps_survey: [ :name, :question, :low_label, :high_label, :detractor_follow_up, :passive_follow_up,
                                  :promoter_follow_up, :thank_you_message, :audience, :frequency, :max_views,
                                  :starts_at, :ends_at, :active, role_ids: [] ])
    end
  end
end
