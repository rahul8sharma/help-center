require "rails_helper"

RSpec.describe "NPS survey activation" do
  let(:project) { create(:project) }

  describe "POST" do
    let(:survey) { create(:nps_survey, project: project, name: "Q4 NPS") }

    it "activates the survey, logging it, and returns to it", :aggregate_failures do
      post project_nps_survey_activation_path(project, survey)

      expect(response).to redirect_to(project_nps_survey_path(project, survey))
      expect(survey.reload).to be_active
      expect(flash[:notice]).to eq("“Q4 NPS” is active.")
      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", action: "updated", changeset: { "active" => [ false, true ] })
    end

    it "returns to the page it was switched on from" do
      post project_nps_survey_activation_path(project, survey), headers: { "HTTP_REFERER" => project_nps_surveys_url(project, page: 2) }

      expect(response).to redirect_to(project_nps_surveys_url(project, page: 2))
    end

    it "activates a restricted survey whose roles have all been deleted" do
      survey.update!(audience: :restricted, roles: [ create(:role, project: project) ])
      survey.roles.sole.destroy!
      post project_nps_survey_activation_path(project, survey)

      expect(survey.reload).to be_active
    end

    it "is a 404 for another project's survey", :aggregate_failures do
      other = create(:nps_survey)
      post project_nps_survey_activation_path(project, other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).not_to be_active
    end
  end

  describe "DELETE" do
    let(:survey) { create(:nps_survey, :active, project: project, name: "Q4 NPS") }

    it "deactivates the survey, logging it, and returns to it", :aggregate_failures do
      delete project_nps_survey_activation_path(project, survey)

      expect(response).to redirect_to(project_nps_survey_path(project, survey))
      expect(response).to have_http_status(:see_other)
      expect(survey.reload).not_to be_active
      expect(flash[:notice]).to eq("“Q4 NPS” is inactive.")
      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", action: "updated", changeset: { "active" => [ true, false ] })
    end

    it "returns to the page it was switched off from" do
      delete project_nps_survey_activation_path(project, survey), headers: { "HTTP_REFERER" => project_nps_surveys_url(project) }

      expect(response).to redirect_to(project_nps_surveys_url(project))
    end

    it "is a 404 for another project's survey", :aggregate_failures do
      other = create(:nps_survey, :active)
      delete project_nps_survey_activation_path(project, other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).to be_active
    end
  end
end
