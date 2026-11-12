require "rails_helper"

RSpec.describe NpsSurveyRole do
  subject { create(:nps_survey_role) }

  it { is_expected.to belong_to(:nps_survey) }
  it { is_expected.to belong_to(:role) }
  it { is_expected.to validate_uniqueness_of(:role_id).scoped_to(:nps_survey_id) }

  it "is unique in the database too" do
    existing = create(:nps_survey_role)
    duplicate = build(:nps_survey_role, nps_survey: existing.nps_survey, role: existing.role)

    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "goes with its role", :aggregate_failures do
    link = create(:nps_survey_role)

    expect { link.role.destroy! }.to change(described_class, :count).by(-1)
    expect(link.nps_survey.reload.roles).to be_empty
  end
end
