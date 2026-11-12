class CreateNpsSurveyViews < ActiveRecord::Migration[8.1]
  def change
    # How often each person has been shown a survey, as popup_views does for popups.
    create_table :nps_survey_views do |t|
      t.references :nps_survey, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :viewer, null: false
      t.integer :views_count, null: false, default: 0
      t.datetime :last_viewed_at, null: false

      t.timestamps
    end
    add_index :nps_survey_views, [ :nps_survey_id, :viewer ], unique: true
    add_check_constraint :nps_survey_views, "views_count >= 0", name: "nps_survey_views_views_count_check"
  end
end
