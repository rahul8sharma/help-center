# A Net Promoter Score survey shown in a corner card over the pages of the sites that
# embed a project's widget (Widget::ShowSurvey): "How likely are you to recommend us?"
# on a 0-10 scale, then a follow-up question that depends on the answer, then thanks.
# Who sees it and how often work as for popups (RoleAudience, DisplayRules); someone
# who has answered is never asked again.
class NpsSurvey < ApplicationRecord
  include RoleAudience
  include DisplayRules
  include Audited

  NAME_LIMIT = 80
  QUESTION_LIMIT = 160
  LABEL_LIMIT = 40
  # The three NPS groups, by score.
  GROUPS = { "detractor" => 0..6, "passive" => 7..8, "promoter" => 9..10 }.freeze
  DEFAULTS = {
    question: "How likely are you to recommend %{project} to a friend or colleague?",
    low_label: "Not likely", high_label: "Very likely",
    detractor_follow_up: "We're sorry to hear that. What could we do better?",
    passive_follow_up: "Thanks! What would make it a 10?",
    promoter_follow_up: "Great to hear! What do you like most?",
    thank_you_message: "Thank you for your feedback!"
  }.freeze

  belongs_to :project
  has_many :nps_survey_roles, dependent: :delete_all
  has_many :roles, through: :nps_survey_roles, before_add: :remember_roles, before_remove: :remember_roles
  has_many :views, class_name: "NpsSurveyView", dependent: :delete_all
  has_many :responses, class_name: "NpsResponse", dependent: :delete_all

  normalizes :name, :question, :low_label, :high_label, :detractor_follow_up, :passive_follow_up,
             :promoter_follow_up, :thank_you_message, with: ->(text) { text.squish.presence }

  validates :name, presence: true, length: { maximum: NAME_LIMIT }
  validates :question, presence: true, length: { maximum: QUESTION_LIMIT }
  validates :low_label, :high_label, length: { maximum: LABEL_LIMIT }
  validates :detractor_follow_up, :passive_follow_up, :promoter_follow_up, :thank_you_message, length: { maximum: QUESTION_LIMIT }

  # Those this viewer hasn't answered yet.
  scope :unanswered_by, ->(viewer) { where.not(id: NpsResponse.where(viewer: viewer).select(:nps_survey_id)) }

  def self.group_for(score) = GROUPS.find { |_group, scores| scores.cover?(score) }&.first

  # A new survey with the default wording, naming the project.
  def self.build_with_defaults(project)
    project.nps_surveys.new(name: "#{project.name} NPS", **DEFAULTS, question: format(DEFAULTS[:question], project: project.name))
  end

  # The follow-up question for a score's group, or nil when staff left it blank (then the survey just thanks them).
  def follow_up_for(score) = public_send(:"#{self.class.group_for(score)}_follow_up")
end
