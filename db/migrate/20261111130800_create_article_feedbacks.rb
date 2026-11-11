class CreateArticleFeedbacks < ActiveRecord::Migration[8.1]
  def change
    create_table :article_feedbacks do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :visitor_token, null: false
      t.string :reaction, null: false

      t.timestamps
    end
    add_index :article_feedbacks, [ :article_id, :visitor_token ], unique: true
    add_check_constraint :article_feedbacks, "reaction IN ('sad', 'neutral', 'happy')", name: "article_feedbacks_reaction_check"
  end
end
