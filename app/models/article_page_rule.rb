class ArticlePageRule < ApplicationRecord
  belongs_to :article, inverse_of: :page_rules

  normalizes :path_pattern, with: ->(pattern) { pattern.strip }

  before_validation :build_like_pattern

  validates :path_pattern, presence: true, format: { with: %r{\A/\S*\z}, message: "must start with / and contain no spaces" }
  validates :path_pattern, uniqueness: { scope: :article_id }

  # "/v2/shop*" -> "/v2/shop%" so the database can match a page path with LIKE.
  def self.like_pattern_for(pattern) = sanitize_sql_like(pattern.to_s).tr("*", "%")

  private

  def build_like_pattern
    self.like_pattern = self.class.like_pattern_for(path_pattern)
  end
end
