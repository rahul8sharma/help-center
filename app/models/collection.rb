class Collection < ApplicationRecord
  include Sluggable
  include Audited

  belongs_to :project
  has_many :articles, dependent: :nullify

  slug_from :name

  validates :name, presence: true
  validates :slug, uniqueness: { scope: :project_id }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:position, :name) }
end
