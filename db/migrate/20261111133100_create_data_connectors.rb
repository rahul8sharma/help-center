class CreateDataConnectors < ActiveRecord::Migration[8.1]
  def change
    # Where the AI reads a signed-in visitor's own data: a Postgres database (as a read-only
    # role) or an HTTP API of the site. Only staff-written lookups (DataQuery) ever run on it.
    create_table :data_connectors do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.string :kind, null: false
      t.string :connection_url, null: false
      t.string :signing_secret

      t.timestamps
    end
    add_check_constraint :data_connectors, "kind IN ('postgres', 'api')", name: "data_connectors_kind_check"
  end
end
