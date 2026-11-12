class Article < ApplicationRecord
  include Sluggable
  include RoleAudience
  include Audited

  belongs_to :project
  belongs_to :collection, optional: true
  has_many :feedbacks, class_name: "ArticleFeedback", dependent: :delete_all
  has_many :article_roles, dependent: :delete_all
  has_many :roles, through: :article_roles, before_add: :remember_roles, before_remove: :remember_roles
  has_rich_text :body

  enum :status, { draft: "draft", published: "published", archived: "archived" }, validate: true

  slug_from :title

  before_save :sync_body_plain
  before_save { self.published_at ||= Time.current if published? }

  validates :title, presence: true
  validates :slug, uniqueness: { scope: :project_id }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :collection_belongs_to_project

  scope :ordered, -> { order(:position, :title) }

  private

  def sync_body_plain
    self.body_plain = body.to_plain_text
  end

  def collection_belongs_to_project
    errors.add(:collection, "must belong to the same project") if collection && collection.project_id != project_id
  end
end
