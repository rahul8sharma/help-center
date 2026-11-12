# A canned answer for the Inbox composer ("saved replies" in Intercom), per project, with the
# variables of EmailVariables plus {{teammate_name}}, filled in for the chat it's used in.
class SavedReply < ApplicationRecord
  include Audited

  BODY_LIMIT = 2_000
  VARIABLES = EmailVariables::VARIABLES.merge("teammate_name" => "Your name").freeze

  belongs_to :project

  normalizes :title, with: ->(title) { title.squish }
  normalizes :body, with: ->(body) { body.strip }

  validates :title, presence: true, length: { maximum: 80 }, uniqueness: { scope: :project_id, case_sensitive: false }
  validates :body, presence: true, length: { maximum: BODY_LIMIT }
  validate :known_variables

  scope :ordered, -> { order(:position, :title) }

  # The body as it would be sent in `chat` by `teammate`.
  def text_for(chat, teammate)
    EmailVariables.new(contact: chat.as_contact, project: chat.project, extra: { "teammate_name" => teammate.first_name }).text(body)
  end

  private

  def known_variables
    unknown = EmailVariables.unknown_in(body, known: VARIABLES.keys)
    errors.add(:body, "uses #{unknown.map { |name| "{{#{name}}}" }.to_sentence}, which #{unknown.one? ? "isn't a variable" : "aren't variables"}") if unknown.any?
  end
end
