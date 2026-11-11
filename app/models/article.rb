class Article < ApplicationRecord
  include Sluggable

  belongs_to :project
  belongs_to :collection, optional: true
  belongs_to :author, class_name: "User", inverse_of: :articles
  has_many :page_rules, class_name: "ArticlePageRule", inverse_of: :article, autosave: true, dependent: :delete_all
  has_many :feedbacks, class_name: "ArticleFeedback", dependent: :delete_all
  has_rich_text :body

  enum :status, { draft: "draft", published: "published", archived: "archived" }, validate: true

  slug_from :title

  before_save :sync_body_plain

  validates :title, presence: true
  validates :slug, uniqueness: { scope: :project_id }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :collection_belongs_to_project

  scope :ordered, -> { order(:position, :title) }

  # One path pattern per line, e.g. "/v2/shop*", for the widget's "suggested for this page" list.
  def page_paths = page_rules.reject(&:marked_for_destruction?).map(&:path_pattern).join("\n")

  def page_paths=(text)
    wanted = text.to_s.lines.map(&:strip).compact_blank.uniq
    page_rules.each { |rule| rule.mark_for_destruction unless wanted.include?(rule.path_pattern) }
    (wanted - page_rules.map(&:path_pattern)).each { |pattern| page_rules.build(path_pattern: pattern) }
  end

  private

  def sync_body_plain
    self.body_plain = body.to_plain_text
  end

  def collection_belongs_to_project
    errors.add(:collection, "must belong to the same project") if collection && collection.project_id != project_id
  end
end
