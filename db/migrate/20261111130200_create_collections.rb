class CreateCollections < ActiveRecord::Migration[8.1]
  def change
    create_table :collections do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :slug, null: false
      t.text :description
      t.string :icon
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :collections, [ :project_id, :slug ], unique: true
    add_index :collections, [ :project_id, :position ]
  end
end
