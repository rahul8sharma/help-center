class SearchQuery < ApplicationRecord
  belongs_to :project
  belongs_to :clicked_article, class_name: "Article", optional: true

  enum :source, { site: "site", widget: "widget" }, validate: true

  normalizes :query, with: ->(query) { query.squish.downcase }

  validates :query, presence: true, length: { maximum: 255 }
  validates :results_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :unanswered, -> { where(results_count: 0) }
  scope :since, ->(time) { where(created_at: time..) }
end
