module Projects
  # Saves a copy of a project (see BuildCopy) with all its collections and articles.
  # The copy gets its own widget key and identity secret, and none of the original's
  # visitor data (conversations, searches, feedback, contact requests). Returns the
  # copy, unsaved and with errors when the form's attributes are invalid.
  class Duplicate < ApplicationService
    COLLECTION_ATTRIBUTES = %w[name slug description icon position].freeze
    ARTICLE_ATTRIBUTES = %w[title slug summary status published_at position].freeze

    def initialize(project:, attributes: {}, builder: BuildCopy)
      @project = project
      @attributes = attributes
      @builder = builder
    end

    def call
      copy = @builder.call(project: @project, attributes: @attributes)
      Project.transaction do
        copy_articles(copy, copy_collections(copy)) if copy.save
      end
      copy
    end

    private

    # Original collection id => its copy, so copied articles keep their collection.
    def copy_collections(copy)
      @project.collections.to_h do |collection|
        [ collection.id, copy.collections.create!(collection.attributes.slice(*COLLECTION_ATTRIBUTES)) ]
      end
    end

    def copy_articles(copy, collections)
      @project.articles.with_rich_text_body.find_each do |article|
        copy.articles.create!(
          article.attributes.slice(*ARTICLE_ATTRIBUTES).merge(collection: collections[article.collection_id], body: article.body.body)
        )
      end
    end
  end
end
