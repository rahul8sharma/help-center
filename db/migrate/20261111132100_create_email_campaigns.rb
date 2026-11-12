class CreateEmailCampaigns < ActiveRecord::Migration[8.1]
  def change
    # An email to a project's contacts; the body is Action Text. Sent once, now or at scheduled_at.
    create_table :email_campaigns do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.string :subject, null: false
      t.string :preheader
      t.string :from_name
      t.string :reply_to
      t.string :template, null: false, default: "branded"
      t.string :audience, null: false, default: "everyone"
      t.string :status, null: false, default: "draft"
      t.datetime :scheduled_at
      t.datetime :sent_at

      t.timestamps
    end
    add_check_constraint :email_campaigns, "char_length(name) BETWEEN 1 AND 80", name: "email_campaigns_name_length"
    add_check_constraint :email_campaigns, "char_length(subject) BETWEEN 1 AND 150", name: "email_campaigns_subject_length"
    add_check_constraint :email_campaigns, "char_length(preheader) <= 150 AND char_length(from_name) <= 80 AND char_length(reply_to) <= 255",
                         name: "email_campaigns_text_length"
    add_check_constraint :email_campaigns, "template IN ('branded', 'plain')", name: "email_campaigns_template_check"
    add_check_constraint :email_campaigns, "audience IN ('everyone', 'restricted')", name: "email_campaigns_audience_check"
    add_check_constraint :email_campaigns, "status IN ('draft', 'scheduled', 'sending', 'sent')", name: "email_campaigns_status_check"
    add_check_constraint :email_campaigns, "(status = 'scheduled') = (scheduled_at IS NOT NULL)", name: "email_campaigns_schedule_check"
    add_check_constraint :email_campaigns, "(status = 'sent') = (sent_at IS NOT NULL)", name: "email_campaigns_sent_check"
  end
end
