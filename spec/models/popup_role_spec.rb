require "rails_helper"

RSpec.describe PopupRole do
  subject { create(:popup_role) }

  it { is_expected.to belong_to(:popup) }
  it { is_expected.to belong_to(:role) }
  it { is_expected.to validate_uniqueness_of(:role_id).scoped_to(:popup_id) }

  it "is unique in the database too" do
    existing = create(:popup_role)
    duplicate = build(:popup_role, popup: existing.popup, role: existing.role)

    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
