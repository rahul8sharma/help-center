# An announcement shown over the pages of the sites that embed a project's widget
# (loader.js opens it in an iframe; see Widget::ShowPopup). Staff choose who sees it
# (RoleAudience), how often each person sees it, and optionally when it runs.
class Popup < ApplicationRecord
  include RoleAudience
  include Audited

  TITLE_LIMIT = 80
  BODY_LIMIT = 1_000
  FOOTER_TEXT_LIMIT = 160
  LINK_LABEL_LIMIT = 40
  MAX_VIEWS = 2..50
  DEFAULT_LINK_LABEL = "Learn more"

  belongs_to :project
  has_many :popup_roles, dependent: :delete_all
  has_many :roles, through: :popup_roles, before_add: :remember_roles, before_remove: :remember_roles
  has_many :views, class_name: "PopupView", dependent: :delete_all
  has_rich_text :body

  # once: one view per person; limited: max_views per person; always: on every page view.
  enum :frequency, { once: "once", limited: "limited", always: "always" }, prefix: true, validate: true

  normalizes :title, :footer_text, :link_label, with: ->(text) { text.squish.presence }
  normalizes :link_url, with: ->(url) { url.strip.presence }

  before_validation { self.max_views = nil unless frequency_limited? }

  validates :title, presence: true, length: { maximum: TITLE_LIMIT }
  validates :footer_text, length: { maximum: FOOTER_TEXT_LIMIT }
  validates :link_label, length: { maximum: LINK_LABEL_LIMIT }
  validates :link_label, absence: { message: "needs a link URL" }, unless: :link_url?
  validates :link_url, length: { maximum: 2_000 }, allow_nil: true,
                       format: { with: %r{\Ahttps?://[^\s/]+\S*\z}i, message: "must be a full web address starting with http:// or https://" }
  validates :max_views, numericality: { only_integer: true, in: MAX_VIEWS }, if: :frequency_limited?
  validates :ends_at, comparison: { greater_than: :starts_at, message: "must be after the start" }, if: -> { starts_at && ends_at }
  validate :body_within_limit

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  # Switched on, and inside its schedule at `now`.
  scope :live, ->(now = Time.current) {
    where(active: true).where("popups.starts_at IS NULL OR popups.starts_at <= ?", now).where("popups.ends_at IS NULL OR popups.ends_at > ?", now)
  }
  # Popups this viewer (PopupView#viewer) hasn't yet been shown as often as each allows.
  scope :due_for, ->(viewer) {
    where(<<~SQL.squish, viewer)
      popups.frequency = 'always' OR COALESCE((SELECT popup_views.views_count FROM popup_views
        WHERE popup_views.popup_id = popups.id AND popup_views.viewer = ?), 0) < COALESCE(popups.max_views, 1)
    SQL
  }

  def link_text = link_label || DEFAULT_LINK_LABEL

  def frequency_text
    if frequency_once? then "Once per person"
    elsif frequency_limited? then "Up to #{max_views} times per person"
    else "On every page view"
    end
  end

  # live, scheduled, ended or inactive, for the staff list.
  def state(now = Time.current)
    if !active? then "inactive"
    elsif starts_at && starts_at > now then "scheduled"
    elsif ends_at && ends_at <= now then "ended"
    else "live"
    end
  end

  private

  def body_within_limit
    length = body.to_plain_text.length
    errors.add(:body, "is too long (#{length} characters; the maximum is #{BODY_LIMIT})") if length > BODY_LIMIT
  end
end
