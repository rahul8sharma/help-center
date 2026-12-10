# Writes an AuditEvent for each create, update and delete of the including model, credited
# to Current.actor (nothing is written without one: seeds, the console, the widget). Updates
# record each changed field as [before, after]; secrets record only that they changed.
# A model may add changes of its own with a private `extra_audit_changes` (RoleAudience adds roles).
module Audited
  extend ActiveSupport::Concern

  # Bookkeeping fields nobody needs to see in the log (remove_logo is the form's box; the logo's own change is logged).
  IGNORED = %w[id project_id created_at updated_at body_plain api_key_last_used_at position remove_logo].freeze
  SECRETS = %w[widget_key identity_secret api_key access_token connection_url signing_secret].freeze
  MAX_VALUE_LENGTH = 300

  included do
    # Action Text saves the body after the record, and its "changed" flag outlives the save,
    # so note here whether this save changes it.
    before_save { @audit_body_changing = try(:rich_text_body)&.changed? }
    after_create_commit { write_audit_event("created") }
    after_update_commit { write_audit_event("updated") }
    after_destroy_commit { write_audit_event("deleted") }
  end

  private

  # The changeset is worked out even with no actor, as that also clears the per-save notes
  # (body, roles), so a later save never reports this one's changes.
  def write_audit_event(action)
    changeset = action == "deleted" ? {} : audit_changeset
    actor = Current.actor or return
    return if action == "updated" && changeset.empty?

    AuditEvent.create!(
      project_id: is_a?(Project) ? id : project_id, auditable_type: self.class.name, auditable_id: id,
      auditable_label: audit_label.to_s.first(MAX_VALUE_LENGTH), action: action, changeset: changeset,
      actor_name: actor.name, actor_email: actor.email, source: actor.source
    )
  end

  def audit_changeset
    changes = saved_changes.except(*IGNORED).to_h do |field, (before, after)|
      [ field, SECRETS.include?(field) ? [ AuditEvent::REDACTED, AuditEvent::REDACTED ] : [ audit_value(before), audit_value(after) ] ]
    end
    changes.merge!(rich_text_changes)
    changes.merge!(extra_audit_changes) if respond_to?(:extra_audit_changes, true)
    changes.reject { |_field, (before, after)| before.blank? && after.blank? }
  end

  # Action Text bodies are saved in their own table, so their change isn't in saved_changes.
  def rich_text_changes
    changing, @audit_body_changing = @audit_body_changing, nil
    rich_text = try(:rich_text_body)
    return {} unless changing && rich_text.saved_change_to_body?

    { "body" => rich_text.saved_change_to_body.map { |content| audit_value(content&.to_plain_text) } }
  end

  # How the log names the record: its title, or else its name.
  def audit_label = respond_to?(:title) ? title : name

  def audit_value(value)
    case value
    when String then value.truncate(MAX_VALUE_LENGTH)
    when Time, ActiveSupport::TimeWithZone then value.utc.iso8601
    else value
    end
  end
end
