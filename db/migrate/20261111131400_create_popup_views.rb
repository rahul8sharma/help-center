class CreatePopupViews < ActiveRecord::Migration[8.1]
  def change
    # How often each person has been shown a popup: "user:<id>" for a verified user, else "visitor:<token>".
    create_table :popup_views do |t|
      t.references :popup, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :viewer, null: false
      t.integer :views_count, null: false, default: 0
      t.datetime :last_viewed_at, null: false

      t.timestamps
    end
    add_index :popup_views, [ :popup_id, :viewer ], unique: true
    add_check_constraint :popup_views, "views_count >= 0", name: "popup_views_views_count_check"
  end
end
