class CreateNpsSurveyRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :nps_survey_roles do |t|
      t.references :nps_survey, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :role, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :nps_survey_roles, [ :nps_survey_id, :role_id ], unique: true
  end
end
