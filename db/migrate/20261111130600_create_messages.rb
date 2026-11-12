class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }
      t.string :role, null: false
      t.text :body, null: false, default: ""
      t.bigint :article_ids, array: true, null: false, default: []
      # An AI answer is written while it streams (pending → streaming → done, or failed).
      t.string :status, null: false, default: "done"
      # What an AI answer drew on besides articles: docs ({path, heading, repository}) and lookups (names).
      t.jsonb :sources, null: false, default: {}

      t.timestamps
    end
    add_check_constraint :messages, "role IN ('visitor', 'bot', 'ai')", name: "messages_role_check"
    add_check_constraint :messages, "status IN ('pending', 'streaming', 'done', 'failed')", name: "messages_status_check"
  end
end
