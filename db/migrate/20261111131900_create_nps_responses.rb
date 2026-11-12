class CreateNpsResponses < ActiveRecord::Migration[8.1]
  def change
    create_table :nps_responses do |t|
      t.references :nps_survey, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :viewer, null: false
      t.integer :score, null: false
      t.text :comment
      t.string :external_user_id
      t.string :user_name
      t.string :user_email
      t.string :page_url

      t.timestamps
    end
    add_index :nps_responses, [ :nps_survey_id, :viewer ], unique: true
    add_index :nps_responses, [ :nps_survey_id, :created_at ]
    add_check_constraint :nps_responses, "score BETWEEN 0 AND 10", name: "nps_responses_score_check"
    add_check_constraint :nps_responses, "char_length(comment) <= 2000", name: "nps_responses_comment_length"
  end
end
