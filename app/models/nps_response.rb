# One person's answer to an NPS survey: a 0-10 score, given first, then an optional
# comment answering the follow-up question. One per person (viewer) per survey.
# `external_user_id` is set only for a verified user; name and email as the widget knew them.
class NpsResponse < ApplicationRecord
  COMMENT_LIMIT = 2_000

  belongs_to :nps_survey

  normalizes :comment, with: ->(comment) { comment.strip.presence }

  validates :viewer, presence: true, uniqueness: { scope: :nps_survey_id }
  validates :score, numericality: { only_integer: true, in: 0..10 }
  validates :comment, length: { maximum: COMMENT_LIMIT }

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :in_group, ->(group) { where(score: NpsSurvey::GROUPS.fetch(group)) }
  scope :with_comment, -> { where.not(comment: nil) }

  def group = NpsSurvey.group_for(score)

  def respondent_name = user_name || user_email || "Anonymous visitor"
end
