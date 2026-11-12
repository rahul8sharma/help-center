class CreateSavedReplies < ActiveRecord::Migration[8.1]
  def change
    # Canned answers for the Inbox composer, per project, with EmailVariables-style {{variables}}.
    create_table :saved_replies do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :title, null: false
      t.text :body, null: false
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :saved_replies, "project_id, lower(title)", unique: true, name: "index_saved_replies_on_project_id_and_lower_title"
    add_index :saved_replies, [ :project_id, :position ]
    add_check_constraint :saved_replies, "char_length(title) BETWEEN 1 AND 80", name: "saved_replies_title_length"
    add_check_constraint :saved_replies, "char_length(body) BETWEEN 1 AND 2000", name: "saved_replies_body_length"
  end
end
