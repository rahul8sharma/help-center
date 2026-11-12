class Message < ApplicationRecord
  # An AI answer still pending or streaming after this long has died with its job.
  STALLED_AFTER = 2.minutes

  belongs_to :conversation, inverse_of: :messages, touch: true

  enum :role, { visitor: "visitor", bot: "bot", ai: "ai" }, validate: true
  # An AI answer is written while it streams. A failed one holds the article suggestions it fell back to.
  enum :status, { pending: "pending", streaming: "streaming", done: "done", failed: "failed" }, validate: true

  validates :body, presence: true, unless: -> { ai? && (pending? || streaming?) }
  validates :body, length: { maximum: ->(message) { message.ai? ? 4_000 : 1_000 } }

  # The suggested articles, in the order the bot ranked them.
  def articles
    by_id = Article.where(id: article_ids).index_by(&:id)
    article_ids.filter_map { |id| by_id[id] }
  end

  def answering? = (pending? || streaming?) && !stalled?

  def stalled? = (pending? || streaming?) && created_at.before?(STALLED_AFTER.ago)

  # Synced docs an AI answer drew on: [{ "path", "heading", "url" }].
  def doc_sources = Array(sources["docs"])

  # The names of the data lookups an AI answer used.
  def lookup_names = Array(sources["lookups"])
end
