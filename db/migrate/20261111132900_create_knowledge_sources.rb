class CreateKnowledgeSources < ActiveRecord::Migration[8.1]
  def change
    # A GitHub repository whose docs (Markdown and text, never code) the AI may quote to anyone.
    create_table :knowledge_sources do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.string :repository, null: false
      t.string :branch, null: false, default: "main"
      t.string :paths, array: true, null: false, default: [ "README.md", "docs/**" ]
      t.string :access_token
      t.string :status, null: false, default: "pending"
      t.datetime :last_synced_at
      t.text :last_error
      t.integer :chunks_count, null: false, default: 0

      t.timestamps
    end
    add_index :knowledge_sources, [ :project_id, :repository, :branch ], unique: true
    add_check_constraint :knowledge_sources, "status IN ('pending', 'syncing', 'ready', 'failed')", name: "knowledge_sources_status_check"
  end
end
