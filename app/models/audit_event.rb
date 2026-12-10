# One change to a project's content or settings, for the project's Activity page: who
# (actor name and email, and whether from the staff area or the REST API), what (the
# record, as it was named then) and, for an update, each changed field before and after.
# Written by Audited; never edited afterwards.
class AuditEvent < ApplicationRecord
  TYPES = { "Article" => "Article", "Collection" => "Collection", "Popup" => "Popup", "NpsSurvey" => "NPS survey",
            "EmailCampaign" => "Email", "Contact" => "Contact", "SavedReply" => "Saved reply", "Role" => "Role",
            "AiAgent" => "AI agent", "KnowledgeSource" => "Knowledge source", "DataConnector" => "Data connector",
            "DataQuery" => "Data lookup", "Ticket" => "Ticket",
            "Project" => "Project settings" }.freeze
  # What an email's status change means, by the status it moved to.
  EMAIL_STATUS_SUMMARIES = { "sending" => "Sent email", "scheduled" => "Scheduled email", "draft" => "Unscheduled email" }.freeze
  # Fields whose values are never stored, only that they changed.
  REDACTED = "[hidden]"
  # Fields shown as plain on and off, and keys shown by name.
  KEY_NAMES = { "widget_key" => "widget key", "identity_secret" => "identity secret", "api_key" => "API key" }.freeze

  belongs_to :project

  enum :action, { created: "created", updated: "updated", deleted: "deleted" }, validate: true
  enum :source, { staff: "staff", api: "api" }, prefix: :from, validate: true

  validates :auditable_type, inclusion: { in: TYPES.keys }
  validates :auditable_id, :auditable_label, :actor_name, presence: true

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def type_name = TYPES.fetch(auditable_type)

  # A one-line description, e.g. "Updated article", "Regenerated the API key", "Disabled the project".
  def summary
    if auditable_type == "Project" && updated? && (keys = changeset.keys & KEY_NAMES.keys).any?
      "Regenerated the #{keys.map { |key| KEY_NAMES.fetch(key) }.to_sentence}"
    elsif auditable_type == "Project" && updated? && changeset.keys == [ "enabled" ]
      changeset["enabled"].last ? "Enabled the project" : "Disabled the project"
    elsif auditable_type == "EmailCampaign" && updated? && (email_summary = EMAIL_STATUS_SUMMARIES[changeset.dig("status", 1)])
      email_summary
    elsif auditable_type == "Contact" && updated? && changeset.keys == [ "unsubscribed_at" ]
      changeset["unsubscribed_at"].last ? "Unsubscribed contact from emails" : "Resubscribed contact to emails"
    else
      "#{action.capitalize} #{type_name_in_sentence}"
    end
  end

  # [ field label, before, after ] for each change, with values ready to show.
  def changes_list
    changeset.map { |field, (before, after)| [ field.humanize, format_value(before), format_value(after) ] }
  end

  private

  # Lowercase mid-sentence, except an acronym such as NPS.
  def type_name_in_sentence = type_name.match?(/\A[A-Z]{2,}\b/) ? type_name : type_name.downcase

  def format_value(value)
    case value
    when nil, "", [] then "(empty)"
    when true then "On"
    when false then "Off"
    when Array then value.join(", ")
    else value.to_s
    end
  end
end
