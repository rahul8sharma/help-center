# How many times one person has been shown an NPS survey (see ViewTally).
class NpsSurveyView < ApplicationRecord
  include ViewTally

  belongs_to :nps_survey
end
