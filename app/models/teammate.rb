# Someone on the support team, who answers chats in the Inbox. There is no login yet: the Inbox's
# "You are" switcher picks the teammate acting (Inbox::BaseController), and a chat assigned to one
# teammate can only be answered by them (Chat#repliable_by?).
class Teammate < ApplicationRecord
  # Online in the widget's eyes: not set to away, and the Inbox was open this recently.
  ONLINE_WINDOW = 5.minutes
  # Avatar colours, picked by id so each teammate keeps theirs.
  COLORS = %w[#4f46e5 #0d9488 #c026d3 #ea580c #2563eb #65a30d].freeze

  has_many :assigned_chats, class_name: "Chat", foreign_key: :assignee_id, inverse_of: :assignee, dependent: nil # nullified by the database
  has_many :chat_messages, dependent: nil # kept, with the author nullified

  normalizes :name, with: ->(name) { name.squish }
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :ordered, -> { order(:name, :id) }
  scope :online, ->(now = Time.current) { where(away: false, last_active_at: (now - ONLINE_WINDOW)..) }

  def online?(now = Time.current) = !away? && last_active_at.present? && last_active_at > now - ONLINE_WINDOW

  def first_name = name.split.first

  def initials = name.split.first(2).map { |part| part[0] }.join.upcase

  def color = COLORS[id.to_i % COLORS.size]

  # Notes the Inbox is open, at most once a minute so page views don't each write.
  def record_activity!(now = Time.current)
    update_column(:last_active_at, now) if last_active_at.nil? || last_active_at < now - 1.minute
  end
end
