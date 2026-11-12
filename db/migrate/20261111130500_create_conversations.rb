class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.references :project, null: false, foreign_key: true, index: false
      # Who the thread belongs to (WidgetSession#viewer_key): "user:<id>" for a verified user, so their
      # answers (which may hold their own account data) are only reachable with their userHash; else "visitor:<browser token>".
      t.string :viewer, null: false
      t.string :external_user_id
      t.boolean :identity_verified, null: false, default: false
      t.string :user_name
      t.string :user_email
      t.string :page_url
      t.datetime :resolved_at

      t.timestamps
    end
    add_index :conversations, [ :project_id, :viewer ], unique: true
  end
end
