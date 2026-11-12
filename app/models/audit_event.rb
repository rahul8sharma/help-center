# One change to a project's content or settings, for the project's Activity page: who
# (actor name and email, and whether from the staff area or the REST API), what (the
# record, as it was named then) and, for an update, each changed field before and after.
# Written by Audited; never edited afterwards.
class AuditEvent < ApplicationRecord
  TYPES = { "Article" => "Article", "Collection" => "Collection", "Popup" => "Popup", "NpsSurvey" => "NPS survey", "Role" => "Role", "Project" => "Project settings" }.freeze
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
    else
      "#{action.capitalize} #{type_name.downcase}"
    end
  end

  # [ field label, before, after ] for each change, with values ready to show.
  def changes_list
    changeset.map { |field, (before, after)| [ field.humanize, format_value(before), format_value(after) ] }
  end

  private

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
