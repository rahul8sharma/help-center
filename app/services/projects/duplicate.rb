module Projects
  # Saves a copy of a project (see BuildCopy) with all its collections, roles, articles, popups, NPS surveys,
  # emails (each a draft, as the copy has nobody to send to yet), saved replies and AI agent settings and repositories. The copy gets its own widget key and
  # identity secret, and none of the original's visitor data (contacts, chats, conversations, searches, feedback,
  # contact requests, popup and survey views, survey responses, email stats, activity). Returns the
  # copy, unsaved and with errors when the form's attributes are invalid.
  class Duplicate < ApplicationService
    COLLECTION_ATTRIBUTES = %w[name slug description icon position].freeze
    ROLE_ATTRIBUTES = %w[name key].freeze
    ARTICLE_ATTRIBUTES = %w[title slug summary status audience published_at position].freeze
    POPUP_ATTRIBUTES = %w[title footer_text link_label link_url audience frequency max_views starts_at ends_at active].freeze
    SURVEY_ATTRIBUTES = %w[name question low_label high_label detractor_follow_up passive_follow_up promoter_follow_up
                           thank_you_message audience frequency max_views starts_at ends_at active].freeze
    EMAIL_ATTRIBUTES = %w[name subject preheader from_name reply_to template audience].freeze
    SAVED_REPLY_ATTRIBUTES = %w[title body position].freeze
    AI_AGENT_ATTRIBUTES = %w[enabled name endpoint_url model tone guidance use_articles].freeze
    KNOWLEDGE_SOURCE_ATTRIBUTES = %w[name repository branch paths].freeze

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
          copy_surveys(copy, roles)
          copy_emails(copy, roles)
          @project.saved_replies.find_each { |reply| copy.saved_replies.create!(reply.attributes.slice(*SAVED_REPLY_ATTRIBUTES)) }
          copy_ai(copy)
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

    def copy_surveys(copy, roles)
      @project.nps_surveys.includes(:nps_survey_roles).find_each do |survey|
        save_as_is(copy.nps_surveys.new(
          survey.attributes.slice(*SURVEY_ATTRIBUTES).merge(roles: roles.values_at(*survey.nps_survey_roles.map(&:role_id)))
        ))
      end
    end

    def copy_emails(copy, roles)
      @project.email_campaigns.with_rich_text_body.includes(:email_campaign_roles).find_each do |email|
        save_as_is(copy.email_campaigns.new(
          email.attributes.slice(*EMAIL_ATTRIBUTES).merge(body: email.body.body, roles: roles.values_at(*email.email_campaign_roles.map(&:role_id)))
        ))
      end
    end

    # The AI agent's settings and repositories, without their secrets (API key, tokens) or synced
    # docs (sync the copy's). Data connectors hold database credentials, so they aren't copied.
    def copy_ai(copy)
      copy.create_ai_agent!(@project.ai_agent.attributes.slice(*AI_AGENT_ATTRIBUTES)) if @project.ai_agent
      @project.knowledge_sources.find_each { |source| copy.knowledge_sources.create!(source.attributes.slice(*KNOWLEDGE_SOURCE_ATTRIBUTES)) }
    end

    # A copy keeps each record exactly as it is, including states the forms wouldn't accept
    # but deleting a role can leave (restricted with no roles: hidden), so it isn't re-validated.
    def save_as_is(record) = record.save!(validate: false)
  end
end
