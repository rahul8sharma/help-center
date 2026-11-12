require "rails_helper"

RSpec.describe NpsSurveyView do
  it_behaves_like "a view tally"

  it "is deleted with its survey" do
    view = create(:nps_survey_view)

    expect { view.nps_survey.destroy! }.to change(described_class, :count).by(-1)
  end
end
