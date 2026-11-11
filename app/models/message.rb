class Message < ApplicationRecord
  belongs_to :conversation, inverse_of: :messages, touch: true

  enum :role, { visitor: "visitor", bot: "bot" }, validate: true

  validates :body, presence: true, length: { maximum: 1_000 }

  # The suggested articles, in the order the bot ranked them.
  def articles
    by_id = Article.where(id: article_ids).index_by(&:id)
    article_ids.filter_map { |id| by_id[id] }
  end
end
