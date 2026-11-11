class CreateSearchQueries < ActiveRecord::Migration[8.1]
  def change
    create_table :search_queries do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :clicked_article, foreign_key: { to_table: :articles, on_delete: :nullify }
      t.string :source, null: false
      t.string :query, null: false
      t.integer :results_count, null: false, default: 0

      t.timestamps
    end
    add_index :search_queries, [ :project_id, :created_at ]
    add_check_constraint :search_queries, "source IN ('site', 'widget')", name: "search_queries_source_check"
  end
end
