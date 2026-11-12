class CreateDataQueries < ActiveRecord::Migration[8.1]
  def change
    # One lookup of a visitor's own data: SQL (postgres) or a path (api) that takes the
    # verified user id. The AI picks lookups by their description; it never writes one.
    create_table :data_queries do |t|
      t.references :data_connector, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.text :description, null: false
      t.text :statement, null: false
      t.boolean :enabled, null: false, default: true
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :data_queries, [ :project_id, :enabled ]
  end
end
