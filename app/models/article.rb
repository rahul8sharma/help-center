class Article < ApplicationRecord
  include Sluggable

  belongs_to :project
  belongs_to :collection, optional: true
  has_many :feedbacks, class_name: "ArticleFeedback", dependent: :delete_all
  has_many :article_roles, dependent: :delete_all
  has_many :roles, through: :article_roles
  has_rich_text :body

  enum :status, { draft: "draft", published: "published", archived: "archived" }, validate: true
  # Everyone, or only visitors with one of the article's roles.
  enum :audience, { everyone: "everyone", restricted: "restricted" }, prefix: true, validate: true

  slug_from :title

  before_validation { self.roles = [] if audience_everyone? }
  before_save :sync_body_plain
  before_save { self.published_at ||= Time.current if published? }

  validates :title, presence: true
  validates :slug, uniqueness: { scope: :project_id }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :collection_belongs_to_project
  validate :roles_chosen_from_project, if: :audience_restricted?

  scope :ordered, -> { order(:position, :title) }
  # What a widget visitor with these role keys may see: everyone's articles, plus
  # those shared with one of their roles.
  scope :visible_to, ->(role_keys) {
    audience_everyone.or(where(id: ArticleRole.joins(:role).where(roles: { key: Array(role_keys) }).select(:article_id)))
  }

  private

  def sync_body_plain
    self.body_plain = body.to_plain_text
  end

  def collection_belongs_to_project
    errors.add(:collection, "must belong to the same project") if collection && collection.project_id != project_id
  end

  def roles_chosen_from_project
    if roles.empty?
      errors.add(:roles, "must include at least one role, or show the article to everyone")
    elsif roles.any? { |role| role.project_id != project_id }
      errors.add(:roles, "must belong to the same project")
    end
  end
end
