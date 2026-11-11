class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :name, null: false
      t.string :slug, null: false, index: { unique: true }
      t.text :description
      t.string :brand_color, null: false, default: "#2563eb"
      t.string :support_email
      t.string :widget_key, null: false, index: { unique: true }
      t.string :identity_secret, null: false
      t.string :allowed_origins, array: true, null: false, default: []
      t.boolean :published, null: false, default: false

      t.timestamps
    end
  end
end
