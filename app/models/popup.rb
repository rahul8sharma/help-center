# An announcement shown over the pages of the sites that embed a project's widget
# (loader.js opens it in an iframe; see Widget::ShowPopup). Staff choose who sees it
# (RoleAudience), and how often and when (DisplayRules).
class Popup < ApplicationRecord
  include RoleAudience
  include DisplayRules
  include Audited

  TITLE_LIMIT = 80
  BODY_LIMIT = 1_000
  FOOTER_TEXT_LIMIT = 160
  LINK_LABEL_LIMIT = 40
  DEFAULT_LINK_LABEL = "Learn more"

  belongs_to :project
  has_many :popup_roles, dependent: :delete_all
  has_many :roles, through: :popup_roles, before_add: :remember_roles, before_remove: :remember_roles
  has_many :views, class_name: "PopupView", dependent: :delete_all
  has_rich_text :body

  normalizes :title, :footer_text, :link_label, with: ->(text) { text.squish.presence }
  normalizes :link_url, with: ->(url) { url.strip.presence }

  validates :title, presence: true, length: { maximum: TITLE_LIMIT }
  validates :footer_text, length: { maximum: FOOTER_TEXT_LIMIT }
  validates :link_label, length: { maximum: LINK_LABEL_LIMIT }
  validates :link_label, absence: { message: "needs a link URL" }, unless: :link_url?
  validates :link_url, length: { maximum: 2_000 }, allow_nil: true,
                       format: { with: %r{\Ahttps?://[^\s/]+\S*\z}i, message: "must be a full web address starting with http:// or https://" }
  validate :body_within_limit

  def link_text = link_label || DEFAULT_LINK_LABEL

  private

  def body_within_limit
    length = body.to_plain_text.length
    errors.add(:body, "is too long (#{length} characters; the maximum is #{BODY_LIMIT})") if length > BODY_LIMIT
  end
end
