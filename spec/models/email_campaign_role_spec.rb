require "rails_helper"

RSpec.describe EmailCampaignRole do
  subject { create(:email_campaign_role) }

  it { is_expected.to belong_to(:email_campaign) }
  it { is_expected.to belong_to(:role) }
  it { is_expected.to validate_uniqueness_of(:role_id).scoped_to(:email_campaign_id) }

  it "is unique in the database too" do
    existing = create(:email_campaign_role)
    duplicate = build(:email_campaign_role, email_campaign: existing.email_campaign, role: existing.role)

    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "is deleted with its role" do
    link = create(:email_campaign_role)

    expect { link.role.destroy! }.to change(described_class, :count).by(-1)
  end
end
