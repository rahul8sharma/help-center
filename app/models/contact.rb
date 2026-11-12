# Someone a project knows, as Intercom keeps its users: one per user id the project's site
# sends. They're recorded when the site identifies a signed-in user with a valid userHash
# (Contacts::Track, from the widget) or sent by its server (POST /api/v1/contacts), and they
# are who emails go to (EmailCampaign#recipients). The widget's userHash signs the user id and
# roles but not the email, so the widget only fills in a missing email (see Contacts::Track).
class Contact < ApplicationRecord
  include Audited

  NAME_LIMIT = 120
  # A sample person for previews and test emails before there are contacts.
  SAMPLE = { external_id: "12345", name: "Alex Morgan", email: "alex.morgan@example.com", role_keys: [] }.freeze

  belongs_to :project
  has_many :email_deliveries, dependent: nil # the database nullifies them, keeping the email's stats
  has_many :chats, dependent: nil # nullified by the database too

  normalizes :external_id, with: ->(id) { id.strip }
  normalizes :name, with: ->(name) { name.squish.presence }
  normalizes :email, with: ->(email) { email.strip.downcase.presence }
  normalizes :role_keys, with: ->(keys) { Widget::VerifyIdentity.normalize_roles(keys) }

  validates :external_id, presence: true, length: { maximum: 255 }, uniqueness: { scope: :project_id }
  validates :name, length: { maximum: NAME_LIMIT }
  validates :email, length: { maximum: 255 }, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true

  scope :recently_seen, -> { order(Arel.sql("last_seen_at DESC NULLS LAST"), id: :desc) }
  # Those an email can go to: with an address, and not unsubscribed.
  scope :emailable, -> { where.not(email: nil).where(unsubscribed_at: nil) }
  scope :with_any_role, ->(keys) { where("contacts.role_keys && ARRAY[?]::varchar[]", Array(keys).presence || [ "" ]) }
  scope :matching, ->(term) {
    pattern = "%#{sanitize_sql_like(term.to_s.strip)}%"
    where("contacts.name ILIKE :pattern OR contacts.email ILIKE :pattern OR contacts.external_id ILIKE :pattern", pattern:)
  }

  def self.sample(project) = project.contacts.new(SAMPLE)

  def first_name = name&.split&.first

  def last_name = name&.split&.drop(1)&.join(" ").presence

  def display_name = name || email || "User #{external_id}"

  def subscribed? = unsubscribed_at.nil?

  # The project's roles this contact has, by key.
  def roles = project.roles.where(key: role_keys).ordered

  private

  def audit_label = display_name
end
