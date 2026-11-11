class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }
      t.string :role, null: false
      t.text :body, null: false
      t.bigint :article_ids, array: true, null: false, default: []

      t.timestamps
    end
    add_check_constraint :messages, "role IN ('visitor', 'bot')", name: "messages_role_check"
  end
end
