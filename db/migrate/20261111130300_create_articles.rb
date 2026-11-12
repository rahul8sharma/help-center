class CreateArticles < ActiveRecord::Migration[8.1]
  def change
    create_table :articles do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :collection, foreign_key: { on_delete: :nullify }
      t.string :title, null: false
      t.string :slug, null: false
      t.text :summary
      t.text :body_plain, null: false, default: ""
      t.string :status, null: false, default: "draft"
      t.string :audience, null: false, default: "everyone"
      t.datetime :published_at
      t.integer :position, null: false, default: 0
      t.virtual :search_vector, type: :tsvector, stored: true, as: <<~SQL.squish
        setweight(to_tsvector('english', coalesce(title, '')), 'A') ||
        setweight(to_tsvector('english', coalesce(summary, '')), 'B') ||
        setweight(to_tsvector('english', coalesce(body_plain, '')), 'C')
      SQL

      t.timestamps
    end
    add_index :articles, [ :project_id, :slug ], unique: true
    add_index :articles, [ :project_id, :status, :position ]
    add_index :articles, :search_vector, using: :gin
    add_index :articles, :title, using: :gin, opclass: :gin_trgm_ops
    add_check_constraint :articles, "status IN ('draft', 'published', 'archived')", name: "articles_status_check"
    add_check_constraint :articles, "audience IN ('everyone', 'restricted')", name: "articles_audience_check"
  end
end
