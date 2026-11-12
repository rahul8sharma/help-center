class CreateChatMessages < ActiveRecord::Migration[8.1]
  def change
    # visitor and teammate messages are the conversation; notes are for the team only; events are the
    # thread's history (assigned, closed, reopened), shown to the team.
    create_table :chat_messages do |t|
      t.references :chat, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :author, null: false
      t.references :teammate, foreign_key: { on_delete: :nullify }
      t.text :body, null: false

      t.timestamps
    end
    add_index :chat_messages, [ :chat_id, :created_at ]
    add_check_constraint :chat_messages, "author IN ('visitor', 'teammate', 'note', 'event')", name: "chat_messages_author_check"
    add_check_constraint :chat_messages, "char_length(body) BETWEEN 1 AND 5000", name: "chat_messages_body_length"
  end
end
