require "rails_helper"

RSpec.describe EmailCampaigns::StatsQuery do
  let(:campaign) { create(:email_campaign, :sent) }

  describe "Stats" do
    let(:stats) { described_class::Stats }

    it "is all zeros when empty" do
      expect(stats.empty.to_h.values).to all(eq(0))
    end

    it "gives a whole-number rate of those sent", :aggregate_failures do
      sent = stats.new(recipients: 3, sent: 3, failed: 0, pending: 0, opened: 2, clicked: 1, unsubscribed: 0)

      expect(sent.rate(2)).to eq(67)
      expect(sent.rate(0)).to eq(0)
    end

    it "has no rate before any were sent" do
      expect(stats.empty.rate(0)).to be_nil
    end
  end

  describe "#call" do
    it "counts the email's deliveries by status and what people did" do
      create(:email_delivery, email_campaign: campaign)
      create(:email_delivery, :sent, email_campaign: campaign)
      create(:email_delivery, :opened, email_campaign: campaign)
      create(:email_delivery, :clicked, email_campaign: campaign)
      create(:email_delivery, :unsubscribed, email_campaign: campaign, opened_at: Time.current)
      create(:email_delivery, :failed, email_campaign: campaign)
      create(:email_delivery, :clicked)

      expect(described_class.new(campaign).call.to_h)
        .to eq(recipients: 6, sent: 4, failed: 1, pending: 1, opened: 3, clicked: 1, unsubscribed: 1)
    end

    it "is empty for an email with no deliveries" do
      expect(described_class.new(campaign).call).to eq(described_class::Stats.empty)
    end
  end

  describe ".summaries" do
    it "gives each email its stats, empty for those not sent, in one query", :aggregate_failures do
      draft = create(:email_campaign)
      create_list(:email_delivery, 2, :opened, email_campaign: campaign)

      summaries = nil
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { summaries = described_class.summaries([ campaign, draft ]) }

      expect(queries).to eq(1)
      expect(summaries.keys).to eq([ campaign.id, draft.id ])
      expect(summaries[campaign.id]).to have_attributes(recipients: 2, sent: 2, opened: 2)
      expect(summaries[draft.id]).to eq(described_class::Stats.empty)
    end

    it "is empty for no emails" do
      expect(described_class.summaries([])).to eq({})
    end
  end
end
