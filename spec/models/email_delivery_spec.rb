require "rails_helper"

RSpec.describe EmailDelivery do
  subject(:delivery) { build(:email_delivery) }

  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }

  describe "associations" do
    it { is_expected.to belong_to(:email_campaign) }
    it { is_expected.to belong_to(:contact).optional }
    it { is_expected.to have_secure_token(:token) }

    it do
      expect(delivery).to define_enum_for(:status)
        .with_values(pending: "pending", sent: "sent", failed: "failed")
        .backed_by_column_of_type(:string)
        .validating
    end

    it "gets a long secret token, and starts pending with no counts", :aggregate_failures do
      saved = create(:email_delivery)

      expect(saved.token).to match(/\A\w{#{described_class::TOKEN_LENGTH}}\z/)
      expect(saved).to have_attributes(status: "pending", opens_count: 0, clicks_count: 0)
    end
  end

  describe "database constraints" do
    let(:saved) { create(:email_delivery) }

    it "enforces the statuses" do
      expect { saved.update_columns(status: "bounced") }.to raise_error(ActiveRecord::StatementInvalid, /email_deliveries_status_check/)
    end

    it "refuses negative counts" do
      expect { saved.update_columns(clicks_count: -1) }.to raise_error(ActiveRecord::StatementInvalid, /email_deliveries_counts_check/)
    end

    it "keeps one delivery per email and contact" do
      duplicate = build(:email_delivery, email_campaign: saved.email_campaign, contact: saved.contact)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "keeps tokens unique" do
      expect { create(:email_delivery).update_columns(token: saved.token) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "scopes" do
    let!(:plain) { create(:email_delivery, :sent) }
    let!(:opened) { create(:email_delivery, :opened) }
    let!(:clicked) { create(:email_delivery, :clicked) }
    let!(:unsubscribed) { create(:email_delivery, :unsubscribed) }
    let!(:failed) { create(:email_delivery, :failed) }

    it "finds those opened, clicked and unsubscribed", :aggregate_failures do
      expect(described_class.opened).to contain_exactly(opened, clicked)
      expect(described_class.clicked).to contain_exactly(clicked)
      expect(described_class.unsubscribed).to contain_exactly(unsubscribed)
    end

    it "filters by each of the Recipients tab's filters, and ignores anything else", :aggregate_failures do
      expect(described_class.filtered_by("opened")).to contain_exactly(opened, clicked)
      expect(described_class.filtered_by("clicked")).to contain_exactly(clicked)
      expect(described_class.filtered_by("unsubscribed")).to contain_exactly(unsubscribed)
      expect(described_class.filtered_by("failed")).to contain_exactly(failed)
      expect(described_class.filtered_by("destroy_all")).to contain_exactly(plain, opened, clicked, unsubscribed, failed)
      expect(described_class.filtered_by(nil).count).to eq(5)
    end
  end

  describe ".link_verifier" do
    it "signs links for clicks only", :aggregate_failures do
      signed = described_class.link_verifier.generate("https://example.com", purpose: :click)

      expect(described_class.link_verifier.verified(signed, purpose: :click)).to eq("https://example.com")
      expect(described_class.link_verifier.verified(signed, purpose: :other)).to be_nil
    end
  end

  describe "#link_purpose" do
    it "is the delivery's own, so a link signed for one delivery doesn't work with another", :aggregate_failures do
      saved, other = create_list(:email_delivery, 2)
      signed = described_class.link_verifier.generate("https://example.com", purpose: saved.link_purpose)

      expect(saved.link_purpose).to eq("click:#{saved.id}")
      expect(described_class.link_verifier.verified(signed, purpose: saved.link_purpose)).to eq("https://example.com")
      expect(described_class.link_verifier.verified(signed, purpose: other.link_purpose)).to be_nil
    end
  end

  describe "#record_open!" do
    let(:saved) { create(:email_delivery, :sent) }

    it "counts each open, keeping when it was first opened", :aggregate_failures do
      saved.record_open!(at: now)
      saved.record_open!(at: now + 1.hour)

      expect(saved.reload).to have_attributes(opens_count: 2, opened_at: now, clicks_count: 0, clicked_at: nil)
    end

    it "uses the current time by default" do
      travel_to(now) { saved.record_open! }

      expect(saved.reload.opened_at).to eq(now)
    end
  end

  describe "#record_click!" do
    let(:saved) { create(:email_delivery, :sent) }

    it "counts each click, and the first as an open too", :aggregate_failures do
      saved.record_click!(at: now)
      saved.record_click!(at: now + 1.hour)

      expect(saved.reload).to have_attributes(clicks_count: 2, clicked_at: now, opened_at: now, opens_count: 0)
    end

    it "keeps an earlier open" do
      saved.record_open!(at: now)
      saved.record_click!(at: now + 1.hour)

      expect(saved.reload.opened_at).to eq(now)
    end

    it "uses the current time by default" do
      travel_to(now) { saved.record_click! }

      expect(saved.reload.clicked_at).to eq(now)
    end
  end

  describe "#unsubscribe!" do
    let(:saved) { create(:email_delivery, :sent) }

    it "unsubscribes the delivery and its contact from every email", :aggregate_failures do
      saved.unsubscribe!(at: now)

      expect(saved.reload.unsubscribed_at).to eq(now)
      expect(saved.contact.reload).to have_attributes(unsubscribed_at: now, subscribed?: false)
    end

    it "keeps the first time when unsubscribed again", :aggregate_failures do
      saved.unsubscribe!(at: now)
      saved.unsubscribe!(at: now + 1.day)

      expect(saved.reload.unsubscribed_at).to eq(now)
      expect(saved.contact.reload.unsubscribed_at).to eq(now)
    end

    it "keeps when a contact who had already unsubscribed did so", :aggregate_failures do
      saved.contact.update!(unsubscribed_at: now - 1.day)
      saved.unsubscribe!(at: now)

      expect(saved.reload.unsubscribed_at).to eq(now)
      expect(saved.contact.reload.unsubscribed_at).to eq(now - 1.day)
    end

    it "works after the contact was deleted" do
      saved.contact.destroy!
      saved.reload.unsubscribe!(at: now)

      expect(saved.reload.unsubscribed_at).to eq(now)
    end

    it "uses the current time by default" do
      travel_to(now) { saved.unsubscribe! }

      expect(saved.reload.unsubscribed_at).to eq(now)
    end
  end

  describe "#fail!" do
    it "marks it failed with the reason, cut to fit", :aggregate_failures do
      saved = create(:email_delivery)
      saved.fail!("550 #{"x" * 300}")

      expect(saved.reload).to be_failed
      expect(saved.error).to eq("550 #{"x" * 251}")
    end

    it "takes any object as the reason" do
      saved = create(:email_delivery)
      saved.fail!(:refused)

      expect(saved.reload.error).to eq("refused")
    end
  end
end
