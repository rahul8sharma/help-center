class CreateNpsSurveys < ActiveRecord::Migration[8.1]
  def change
    create_table :nps_surveys do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.string :question, null: false
      t.string :low_label
      t.string :high_label
      t.string :detractor_follow_up
      t.string :passive_follow_up
      t.string :promoter_follow_up
      t.string :thank_you_message
      t.string :audience, null: false, default: "everyone"
      t.string :frequency, null: false, default: "once"
      t.integer :max_views
      t.datetime :starts_at
      t.datetime :ends_at
      t.boolean :active, null: false, default: false

      t.timestamps
    end
    add_check_constraint :nps_surveys, "char_length(name) BETWEEN 1 AND 80", name: "nps_surveys_name_length"
    add_check_constraint :nps_surveys, "char_length(question) BETWEEN 1 AND 160", name: "nps_surveys_question_length"
    add_check_constraint :nps_surveys, "char_length(low_label) <= 40 AND char_length(high_label) <= 40", name: "nps_surveys_label_length"
    add_check_constraint :nps_surveys, "char_length(detractor_follow_up) <= 160 AND char_length(passive_follow_up) <= 160 " \
                                       "AND char_length(promoter_follow_up) <= 160 AND char_length(thank_you_message) <= 160",
                         name: "nps_surveys_text_length"
    add_check_constraint :nps_surveys, "audience IN ('everyone', 'restricted')", name: "nps_surveys_audience_check"
    add_check_constraint :nps_surveys, "frequency IN ('once', 'limited', 'always')", name: "nps_surveys_frequency_check"
    add_check_constraint :nps_surveys, "(frequency = 'limited') = (max_views IS NOT NULL) AND (max_views IS NULL OR max_views BETWEEN 2 AND 50)",
                         name: "nps_surveys_max_views_check"
    add_check_constraint :nps_surveys, "starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at", name: "nps_surveys_schedule_check"
  end
end
