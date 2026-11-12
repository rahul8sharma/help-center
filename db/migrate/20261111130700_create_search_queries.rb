class CreateSearchQueries < ActiveRecord::Migration[8.1]
  def change
    create_table :search_queries do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :query, null: false
      t.integer :results_count, null: false, default: 0

      t.timestamps
    end
    add_index :search_queries, [ :project_id, :created_at ]
  end
end
