require "rails_helper"

RSpec.describe PopupView do
  subject(:popup_view) { build(:popup_view) }

  let(:popup) { create(:popup) }
  let(:at) { Time.zone.local(2026, 11, 12, 9, 30) }

  it { is_expected.to belong_to(:popup) }
  it { is_expected.to validate_presence_of(:viewer) }
  it { is_expected.to validate_numericality_of(:views_count).only_integer.is_greater_than_or_equal_to(0) }

  describe "database constraints" do
    it "keeps one row per popup and viewer" do
      create(:popup_view, popup: popup, viewer: "user:42")

      expect { build(:popup_view, popup: popup, viewer: "user:42").save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "refuses a negative count" do
      expect { create(:popup_view).update_columns(views_count: -1) }
        .to raise_error(ActiveRecord::StatementInvalid, /popup_views_views_count_check/)
    end
  end

  describe ".record" do
    it "counts a first view", :aggregate_failures do
      expect { described_class.record(popup: popup, viewer: "user:42", at: at) }.to change(described_class, :count).by(1)

      expect(described_class.sole).to have_attributes(popup: popup, viewer: "user:42", views_count: 1,
                                                     last_viewed_at: at, created_at: at, updated_at: at)
    end

    it "adds to the count of a viewer who has seen it before, keeping when they first did", :aggregate_failures do
      described_class.record(popup: popup, viewer: "user:42", at: at)
      later = at + 1.day

      expect { described_class.record(popup: popup, viewer: "user:42", at: later) }.not_to change(described_class, :count)
      expect(described_class.sole).to have_attributes(views_count: 2, last_viewed_at: later, created_at: at, updated_at: later)
    end

    it "counts each viewer and popup separately" do
      other_popup = create(:popup, project: popup.project)
      described_class.record(popup: popup, viewer: "user:42", at: at)
      described_class.record(popup: popup, viewer: "visitor:abc", at: at)
      described_class.record(popup: other_popup, viewer: "user:42", at: at)
      described_class.record(popup: popup, viewer: "user:42", at: at)

      expect(described_class.order(:id).pluck(:popup_id, :viewer, :views_count))
        .to eq([ [ popup.id, "user:42", 2 ], [ popup.id, "visitor:abc", 1 ], [ other_popup.id, "user:42", 1 ] ])
    end

    it "uses the current time by default" do
      travel_to(at) { described_class.record(popup: popup, viewer: "user:42") }

      expect(described_class.sole.last_viewed_at).to eq(at)
    end
  end
end
