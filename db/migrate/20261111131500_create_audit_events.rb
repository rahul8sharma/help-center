class CreateAuditEvents < ActiveRecord::Migration[8.1]
  def change
    # Never updated, so no updated_at. No user reference yet: there is no login (see Actor).
    create_table :audit_events do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :auditable_type, null: false
      t.bigint :auditable_id, null: false
      t.string :auditable_label, null: false
      t.string :action, null: false
      t.jsonb :changeset, null: false, default: {}
      t.string :actor_name, null: false
      t.string :actor_email
      t.string :source, null: false
      t.datetime :created_at, null: false
    end
    add_index :audit_events, [ :project_id, :created_at ]
    add_index :audit_events, [ :auditable_type, :auditable_id ]
    add_check_constraint :audit_events, "action IN ('created', 'updated', 'deleted')", name: "audit_events_action_check"
    add_check_constraint :audit_events, "source IN ('staff', 'api')", name: "audit_events_source_check"
    add_check_constraint :audit_events, "auditable_type IN ('Article', 'Collection', 'Popup', 'NpsSurvey', 'EmailCampaign', 'Contact', 'SavedReply', 'Role', 'AiAgent', 'KnowledgeSource', 'DataConnector', 'DataQuery', 'Ticket', 'Project')", name: "audit_events_auditable_type_check"
  end
end
