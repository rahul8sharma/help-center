class CreateEmailCampaignRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :email_campaign_roles do |t|
      t.references :email_campaign, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :role, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :email_campaign_roles, [ :email_campaign_id, :role_id ], unique: true
  end
end
