class CreateEmailDeliveries < ActiveRecord::Migration[8.1]
  def change
    # One email to one contact. The address and name are copied at send time, so the stats
    # stay readable after the contact changes or is deleted. `token` is the secret in its
    # open, click and unsubscribe links.
    create_table :email_deliveries do |t|
      t.references :email_campaign, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :contact, foreign_key: { on_delete: :nullify }
      t.string :email, null: false
      t.string :name
      t.string :token, null: false
      t.string :status, null: false, default: "pending"
      t.string :error
      t.datetime :sent_at
      t.datetime :opened_at
      t.datetime :clicked_at
      t.datetime :unsubscribed_at
      t.integer :opens_count, null: false, default: 0
      t.integer :clicks_count, null: false, default: 0

      t.timestamps
    end
    add_index :email_deliveries, [ :email_campaign_id, :contact_id ], unique: true
    add_index :email_deliveries, [ :email_campaign_id, :status ]
    add_index :email_deliveries, :token, unique: true
    add_check_constraint :email_deliveries, "status IN ('pending', 'sent', 'failed')", name: "email_deliveries_status_check"
    add_check_constraint :email_deliveries, "opens_count >= 0 AND clicks_count >= 0", name: "email_deliveries_counts_check"
  end
end
