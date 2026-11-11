# Generates a URL slug from a source attribute and uses it in URLs.
module Sluggable
  extend ActiveSupport::Concern

  FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  class_methods do
    def slug_from(attribute)
      before_validation { self.slug = send(attribute).to_s.parameterize if slug.blank? }
    end
  end

  included do
    normalizes :slug, with: ->(slug) { slug.strip.downcase }
    validates :slug, presence: true, format: { with: FORMAT, message: "may only contain lowercase letters, numbers and dashes" }
  end

  def to_param
    slug_was.presence || slug
  end
end
