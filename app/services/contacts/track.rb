module Contacts
  # Records the signed-in user a widget session identifies, as Intercom does when its
  # messenger boots: creates the contact the first time, and after that keeps their name and
  # roles up to date and notes when they were last seen. Only for a verified session (its
  # userHash checked), so nobody can make a contact by editing a page. The userHash covers the
  # user id and roles but not the email, so the widget only fills in a missing email: emails
  # go there, and a replayed hash mustn't redirect someone's mail. Your server changes it
  # through the REST API.
  class Track < ApplicationService
    def initialize(project:, session:, now: Time.current)
      @project = project
      @session = session
      @now = now
    end

    def call
      return unless @session.verified? && @session.user_id

      # One statement, so two page views at once can't both insert. A name left out keeps the old one, and
      # no roles keeps those the REST API set.
      Contact.upsert(
        { project_id: @project.id, external_id: @session.user_id, name: normalized(:name), email: normalized(:email),
          role_keys: @session.roles, first_seen_at: @now, last_seen_at: @now, created_at: @now, updated_at: @now },
        unique_by: %i[project_id external_id],
        on_duplicate: Arel.sql(<<~SQL.squish)
          name = COALESCE(EXCLUDED.name, contacts.name), email = COALESCE(contacts.email, EXCLUDED.email),
          role_keys = CASE WHEN cardinality(EXCLUDED.role_keys) > 0 THEN EXCLUDED.role_keys ELSE contacts.role_keys END,
          last_seen_at = EXCLUDED.last_seen_at, updated_at = EXCLUDED.updated_at
        SQL
      )
    end

    private

    # The model's normalization (upsert skips it); an email that isn't valid isn't kept.
    def normalized(field)
      value = Contact.normalize_value_for(field, @session.public_send(field))
      value if field != :email || value.nil? || value.match?(URI::MailTo::EMAIL_REGEXP)
    end
  end
end
