module Projects
  module EmailCampaigns
    # An email's Recipients tab: who it went to and what each did with it.
    class RecipientsController < BaseController
      PER_PAGE = 20

      def index
        deliveries = @campaign.deliveries.filtered_by(params[:filter]).order(:id)
        deliveries = deliveries.where("email_deliveries.email ILIKE :q OR email_deliveries.name ILIKE :q", q: "%#{EmailDelivery.sanitize_sql_like(params[:q].to_s.strip)}%") if params[:q].present?
        @pagination = Pagination.new(deliveries, page: params[:page], per_page: PER_PAGE)
        @deliveries = @pagination.records
        @stats = ::EmailCampaigns::StatsQuery.new(@campaign).call
      end
    end
  end
end
