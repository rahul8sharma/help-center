class CreateArticlePageRules < ActiveRecord::Migration[8.1]
  def change
    create_table :article_page_rules do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :path_pattern, null: false
      t.string :like_pattern, null: false

      t.timestamps
    end
    add_index :article_page_rules, [ :article_id, :path_pattern ], unique: true
  end
end
