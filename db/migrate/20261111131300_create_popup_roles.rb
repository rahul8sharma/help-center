class CreatePopupRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :popup_roles do |t|
      t.references :popup, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :role, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :popup_roles, [ :popup_id, :role_id ], unique: true
  end
end
