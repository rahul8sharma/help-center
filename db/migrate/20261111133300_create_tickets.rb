class CreateTickets < ActiveRecord::Migration[8.1]
  def change
    # A ticket for the engineering team, filed from an Inbox chat and shaped like an Azure DevOps work
    # item (type, title, description, priority 1-4, tags). The AI agent drafts it from the chat; a
    # teammate checks it and creates it. Sending it to Azure DevOps comes later.
    create_table :tickets do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :chat, null: false, foreign_key: true
      t.references :teammate, foreign_key: { on_delete: :nullify }
      t.string :work_item_type, null: false
      t.string :title, null: false
      t.text :description, null: false
      t.integer :priority, null: false, default: 2
      t.string :tags, array: true, null: false, default: []
      t.boolean :ai_drafted, null: false, default: false

      t.timestamps
    end
    add_index :tickets, [ :project_id, :created_at ]
    add_check_constraint :tickets, "work_item_type IN ('bug', 'task', 'user_story', 'issue')", name: "tickets_work_item_type_check"
    add_check_constraint :tickets, "priority BETWEEN 1 AND 4", name: "tickets_priority_check"
    add_check_constraint :tickets, "char_length(title) <= 255 AND char_length(description) <= 10000 AND cardinality(tags) <= 10",
                         name: "tickets_text_length"
  end
end
