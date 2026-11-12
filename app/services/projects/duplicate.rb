module Projects
  # Copies a project's settings, collections and articles into a new project named
  # "<name> (copy)". The copy gets its own widget key and identity secret, and none
  # of the original's visitor data (conversations, searches, feedback, contact requests).
  class Duplicate < ApplicationService
    PROJECT_ATTRIBUTES = %w[description brand_color support_email allowed_origins].freeze
    COLLECTION_ATTRIBUTES = %w[name slug description icon position].freeze
    ARTICLE_ATTRIBUTES = %w[title slug summary status published_at position].freeze

    def initialize(project:)
      @project = project
    end

    def call
      Project.transaction do
        copy = Project.new(@project.attributes.slice(*PROJECT_ATTRIBUTES).merge(name: copy_name))
        copy.logo.attach(@project.logo.blob) if @project.logo.attached?
        copy.save!
        copy_articles(copy, copy_collections(copy))
        copy
      end
    end

    private

    # "OneView (copy)", then "OneView (copy 2)" and so on, until the slug is free.
    def copy_name
      (1..).lazy
        .map { |n| n == 1 ? "#{@project.name} (copy)" : "#{@project.name} (copy #{n})" }
        .find { |name| !Project.exists?(slug: name.parameterize) }
    end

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
