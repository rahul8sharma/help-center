class CreateChats < ActiveRecord::Migration[8.1]
  def change
    # A live chat between a widget visitor and the support team (the widget's Support tab and the
    # Inbox). `viewer` is WidgetSession#viewer_key: a verified user across devices, else one browser;
    # each has at most one open chat per project. The last_* columns keep the Inbox list to one query.
    create_table :chats do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :viewer, null: false
      t.string :visitor_token, null: false
      t.references :contact, foreign_key: { on_delete: :nullify }
      t.string :external_user_id
      t.boolean :identity_verified, null: false, default: false
      t.string :name
      t.string :email
      t.string :page_url
      t.string :status, null: false, default: "open"
      t.references :assignee, foreign_key: { to_table: :teammates, on_delete: :nullify }
      t.boolean :priority, null: false, default: false
      t.string :preview, null: false, default: ""
      t.datetime :last_message_at, null: false
      t.datetime :last_visitor_message_at
      t.datetime :last_agent_message_at
      t.datetime :agent_last_read_at
      t.datetime :visitor_last_read_at
      t.datetime :closed_at
      t.string :closed_by
      t.integer :rating
      t.datetime :rated_at

      t.timestamps
    end
    add_index :chats, [ :project_id, :viewer ], unique: true, where: "status = 'open'", name: "index_chats_one_open_per_viewer"
    add_index :chats, [ :project_id, :viewer, :created_at ]
    add_index :chats, [ :status, :last_message_at ]
    add_check_constraint :chats, "status IN ('open', 'closed')", name: "chats_status_check"
    add_check_constraint :chats, "(status = 'closed') = (closed_at IS NOT NULL) AND (status = 'closed') = (closed_by IS NOT NULL)", name: "chats_closed_check"
    add_check_constraint :chats, "closed_by IN ('visitor', 'teammate')", name: "chats_closed_by_check"
    add_check_constraint :chats, "rating IS NULL OR (rating BETWEEN 1 AND 3 AND rated_at IS NOT NULL)", name: "chats_rating_check"
    add_check_constraint :chats, "char_length(name) <= 120 AND char_length(email) <= 255 AND char_length(preview) <= 160", name: "chats_text_length"
  end
end
