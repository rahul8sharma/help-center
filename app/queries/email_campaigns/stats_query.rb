module EmailCampaigns
  # How an email did: how many it went to, were sent, failed or are waiting, and how many
  # people opened it, clicked a link and unsubscribed. Rates are out of those sent.
  class StatsQuery
    Stats = Data.define(:recipients, :sent, :failed, :pending, :opened, :clicked, :unsubscribed) do
      def self.empty = new(recipients: 0, sent: 0, failed: 0, pending: 0, opened: 0, clicked: 0, unsubscribed: 0)

      # A whole-number percentage of the emails sent; nil before any were sent.
      def rate(count) = (sent.positive? ? (count * 100.0 / sent).round : nil)
    end

    COUNTS = [
      "COUNT(*)", "COUNT(*) FILTER (WHERE status = 'sent')", "COUNT(*) FILTER (WHERE status = 'failed')",
      "COUNT(*) FILTER (WHERE status = 'pending')", "COUNT(opened_at)", "COUNT(clicked_at)", "COUNT(unsubscribed_at)"
    ].map { |sql| Arel.sql(sql) }.freeze

    # Campaign id => Stats, for a page of the list, in one query.
    def self.summaries(campaigns)
      rows = EmailDelivery.where(email_campaign_id: campaigns.map(&:id)).group(:email_campaign_id).pluck(:email_campaign_id, *COUNTS)
      found = rows.to_h { |id, *counts| [ id, Stats.new(*counts) ] }
      campaigns.to_h { |campaign| [ campaign.id, found.fetch(campaign.id) { Stats.empty } ] }
    end

    def initialize(campaign)
      @campaign = campaign
    end

    def call = self.class.summaries([ @campaign ]).fetch(@campaign.id)
  end
end
