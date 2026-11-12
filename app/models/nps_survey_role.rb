class NpsSurveyRole < ApplicationRecord
  belongs_to :nps_survey
  belongs_to :role

  validates :role_id, uniqueness: { scope: :nps_survey_id }
end
