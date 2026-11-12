class CreateArticleRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :article_roles do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :role, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :article_roles, [ :article_id, :role_id ], unique: true
  end
end
