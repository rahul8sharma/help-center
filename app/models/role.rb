# Who an article, popup, survey or email is for. A site embedding the widget names the visitor's roles
# by key in HelpCenter("identify", { roles: [...] }); see RoleAudience.visible_to.
class Role < ApplicationRecord
  include Audited

  KEY_FORMAT = /\A[a-z0-9]+(?:[_-][a-z0-9]+)*\z/

  belongs_to :project
  has_many :article_roles, dependent: :delete_all
  has_many :articles, through: :article_roles
  has_many :popup_roles, dependent: :delete_all
  has_many :popups, through: :popup_roles
  has_many :nps_survey_roles, dependent: :delete_all
  has_many :nps_surveys, through: :nps_survey_roles
  has_many :email_campaign_roles, dependent: :delete_all
  has_many :email_campaigns, through: :email_campaign_roles

  normalizes :name, with: ->(name) { name.squish }
  normalizes :key, with: ->(key) { key.strip.downcase }

  before_validation { self.key = name.to_s.parameterize(separator: "_") if key.blank? }

  validates :name, presence: true, uniqueness: { scope: :project_id, case_sensitive: false }
  validates :key, presence: true, uniqueness: { scope: :project_id },
                  format: { with: KEY_FORMAT, message: "may only contain lowercase letters, numbers, dashes and underscores" }

  scope :ordered, -> { order(:name) }
end
