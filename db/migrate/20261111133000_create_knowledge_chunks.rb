class CreateKnowledgeChunks < ActiveRecord::Migration[8.1]
  def change
    # A section of one synced doc, searched like articles (weighted full text).
    create_table :knowledge_chunks do |t|
      t.references :knowledge_source, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: true, index: false
      t.string :path, null: false
      t.string :heading, null: false
      t.text :content, null: false
      t.integer :position, null: false
      t.virtual :search_vector, type: :tsvector, stored: true, as: <<~SQL.squish
        setweight(to_tsvector('english', coalesce(heading, '')), 'A') ||
        setweight(to_tsvector('english', coalesce(content, '')), 'C')
      SQL
      t.datetime :created_at, null: false
    end
    add_index :knowledge_chunks, :project_id
    add_index :knowledge_chunks, :search_vector, using: :gin
  end
end
