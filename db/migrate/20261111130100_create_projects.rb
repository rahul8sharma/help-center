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
      t.string :api_key, null: false, index: { unique: true }
      t.datetime :api_key_last_used_at
      t.boolean :require_verified_identity, null: false, default: false
      t.string :allowed_origins, array: true, null: false, default: []
      t.boolean :enabled, null: false, default: true
      t.string :widget_tabs, array: true, null: false, default: %w[home ask articles support]

      t.timestamps

      t.check_constraint "cardinality(widget_tabs) > 0 AND widget_tabs <@ ARRAY['home', 'ask', 'articles', 'support']::varchar[]",
                         name: "projects_widget_tabs_check"
    end
  end
end
