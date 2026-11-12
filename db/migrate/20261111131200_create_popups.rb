class CreatePopups < ActiveRecord::Migration[8.1]
  def change
    create_table :popups do |t|
      t.references :project, null: false, foreign_key: true
      t.string :title, null: false
      t.string :footer_text
      t.string :link_label
      t.string :link_url
      t.string :audience, null: false, default: "everyone"
      t.string :frequency, null: false, default: "once"
      t.integer :max_views
      t.datetime :starts_at
      t.datetime :ends_at
      t.boolean :active, null: false, default: false

      t.timestamps
    end
    add_check_constraint :popups, "char_length(title) BETWEEN 1 AND 80", name: "popups_title_length"
    add_check_constraint :popups, "char_length(footer_text) <= 160", name: "popups_footer_text_length"
    add_check_constraint :popups, "char_length(link_label) <= 40", name: "popups_link_label_length"
    add_check_constraint :popups, "char_length(link_url) <= 2000", name: "popups_link_url_length"
    # Web addresses only (never javascript: or data:), as Popup validates.
    add_check_constraint :popups, "link_url ~* '^https?://[^[:space:]/]+[^[:space:]]*$'", name: "popups_link_url_format"
    add_check_constraint :popups, "audience IN ('everyone', 'restricted')", name: "popups_audience_check"
    add_check_constraint :popups, "frequency IN ('once', 'limited', 'always')", name: "popups_frequency_check"
    # A view limit belongs to "limited" popups only.
    add_check_constraint :popups, "(frequency = 'limited') = (max_views IS NOT NULL) AND (max_views IS NULL OR max_views BETWEEN 2 AND 50)",
                         name: "popups_max_views_check"
    add_check_constraint :popups, "starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at", name: "popups_schedule_check"
  end
end
