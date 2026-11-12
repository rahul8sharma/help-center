# One line of a Chat: what the visitor or a teammate wrote, a teammate's internal note, or an event
# in the chat's history (assigned, closed, reopened), which only the team sees. Written through
# Chat#post! and Chat#record_event!.
class ChatMessage < ApplicationRecord
  BODY_LIMIT = 5_000

  belongs_to :chat
  belongs_to :teammate, optional: true

  enum :author, { visitor: "visitor", teammate: "teammate", note: "note", event: "event" }, prefix: :by, validate: true

  normalizes :body, with: ->(body) { body.strip }

  validates :body, presence: true, length: { maximum: BODY_LIMIT }
  validates :teammate, presence: true, if: -> { by_teammate? || by_note? }

  scope :chronological, -> { order(:created_at, :id) }
  # What the visitor sees: the conversation itself, not the team's notes or history.
  scope :for_visitor, -> { where(author: %w[visitor teammate]) }
end
