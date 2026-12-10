# A ticket for the engineering team, filed from an Inbox chat (like Intercom's tickets linked to a
# conversation) and shaped like an Azure DevOps work item. The AI agent drafts it from the chat
# (Tickets::Draft); a teammate checks and creates it (Chat#file_ticket), and it stays on the chat.
# Sending it to Azure DevOps comes later.
class Ticket < ApplicationRecord
  include Audited

  TYPES = { "bug" => "Bug", "user_story" => "User Story", "task" => "Task", "issue" => "Issue" }.freeze
  # Azure DevOps priorities: 1 is the most urgent.
  PRIORITIES = { 1 => "1 · Critical", 2 => "2 · High", 3 => "3 · Medium", 4 => "4 · Low" }.freeze
  DEFAULT_PRIORITY = 2
  TITLE_LIMIT = 255
  DESCRIPTION_LIMIT = 10_000
  TAG_LIMIT = 10
  TAG_LENGTH = 40

  belongs_to :project
  belongs_to :chat
  belongs_to :teammate, optional: true

  enum :work_item_type, TYPES.keys.index_by(&:itself), validate: true

  before_validation { self.project = chat&.project }
  normalizes :title, with: ->(title) { title.squish }
  normalizes :description, with: ->(text) { text.strip }
  normalizes :tags, with: ->(tags) { tags.map { |tag| tag.to_s.squish }.compact_blank.uniq }

  validates :title, presence: true, length: { maximum: TITLE_LIMIT }
  validates :description, presence: true, length: { maximum: DESCRIPTION_LIMIT }
  validates :priority, inclusion: { in: PRIORITIES.keys }
  validates :tags, length: { maximum: TAG_LIMIT, message: "can't be more than #{TAG_LIMIT}" }
  validate :tags_are_short

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def number = "##{id}"

  def type_name = TYPES.fetch(work_item_type)

  def priority_name = PRIORITIES.fetch(priority)

  # The form's comma-separated tags.
  def tags_text = tags.join(", ")

  def tags_text=(text)
    self.tags = text.to_s.split(",")
  end

  private

  def tags_are_short
    errors.add(:tags, "can each be at most #{TAG_LENGTH} characters") if tags.any? { |tag| tag.length > TAG_LENGTH }
  end
end
