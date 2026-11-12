module Projects
  # Saves a copy of a project (see BuildCopy) with all its collections, roles, articles and popups.
  # The copy gets its own widget key and identity secret, and none of the original's
  # visitor data (conversations, searches, feedback, contact requests, popup views). Returns the
  # copy, unsaved and with errors when the form's attributes are invalid.
  class Duplicate < ApplicationService
    COLLECTION_ATTRIBUTES = %w[name slug description icon position].freeze
    ROLE_ATTRIBUTES = %w[name key].freeze
    ARTICLE_ATTRIBUTES = %w[title slug summary status audience published_at position].freeze
    POPUP_ATTRIBUTES = %w[title footer_text link_label link_url audience frequency max_views starts_at ends_at active].freeze

    def initialize(project:, attributes: {}, builder: BuildCopy)
      @project = project
      @attributes = attributes
      @builder = builder
    end

    def call
      copy = @builder.call(project: @project, attributes: @attributes)
      Project.transaction do
        if copy.save
          roles = copy_roles(copy)
          copy_articles(copy, copy_collections(copy), roles)
          copy_popups(copy, roles)
        end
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

    # Original role id => its copy, so copied articles keep their roles.
    def copy_roles(copy)
      @project.roles.to_h { |role| [ role.id, copy.roles.create!(role.attributes.slice(*ROLE_ATTRIBUTES)) ] }
    end

    def copy_articles(copy, collections, roles)
      @project.articles.with_rich_text_body.includes(:article_roles).find_each do |article|
        save_as_is(copy.articles.new(
          article.attributes.slice(*ARTICLE_ATTRIBUTES).merge(
            collection: collections[article.collection_id], body: article.body.body,
            roles: roles.values_at(*article.article_roles.map(&:role_id))
          )
        ))
      end
    end

    def copy_popups(copy, roles)
      @project.popups.with_rich_text_body.includes(:popup_roles).find_each do |popup|
        save_as_is(copy.popups.new(
          popup.attributes.slice(*POPUP_ATTRIBUTES).merge(body: popup.body.body, roles: roles.values_at(*popup.popup_roles.map(&:role_id)))
        ))
      end
    end

    # A copy keeps each record exactly as it is, including states the forms wouldn't accept
    # but deleting a role can leave (restricted with no roles: hidden), so it isn't re-validated.
    def save_as_is(record) = record.save!(validate: false)
  end
end
