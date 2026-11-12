class EmailCampaignRole < ApplicationRecord
  belongs_to :email_campaign
  belongs_to :role

  validates :role_id, uniqueness: { scope: :email_campaign_id }
end
