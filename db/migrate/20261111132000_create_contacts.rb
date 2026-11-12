class CreateContacts < ActiveRecord::Migration[8.1]
  def change
    # The people a project knows: one per user id its site sends (identify with a valid userHash,
    # or the REST API). role_keys are kept as sent, not tied to the roles table.
    create_table :contacts do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :external_id, null: false
      t.string :email
      t.string :name
      t.string :role_keys, array: true, null: false, default: []
      t.datetime :first_seen_at
      t.datetime :last_seen_at
      t.datetime :unsubscribed_at

      t.timestamps
    end
    add_index :contacts, [ :project_id, :external_id ], unique: true
    add_index :contacts, [ :project_id, :last_seen_at ]
    add_index :contacts, :role_keys, using: :gin
    add_check_constraint :contacts, "char_length(external_id) BETWEEN 1 AND 255", name: "contacts_external_id_length"
    add_check_constraint :contacts, "char_length(name) <= 120", name: "contacts_name_length"
    add_check_constraint :contacts, "char_length(email) <= 255 AND email ~ '^[^@[:space:]]+@[^@[:space:]]+$'", name: "contacts_email_format"
  end
end
