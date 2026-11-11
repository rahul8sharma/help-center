class CreateContactRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :contact_requests do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :conversation, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.string :email, null: false
      t.text :message, null: false
      t.string :page_url

      t.timestamps
    end
    add_index :contact_requests, [ :project_id, :created_at ]
  end
end
