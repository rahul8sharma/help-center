module Projects
  # Emails (EmailCampaign): the list with each one's stats, the page of one (its preview, or
  # once sent, its stats; EmailCampaigns::RecipientsController is the Recipients tab) and the
  # form beside its live preview (EmailPreviewsController). Sending and scheduling are
  # EmailCampaigns::DeliveriesController and SchedulesController.
  class EmailCampaignsController < BaseController
    before_action :set_campaign, only: %i[show edit update destroy]
    before_action :require_editable, only: %i[edit update]

    def index
      @pagination = Pagination.new(@project.email_campaigns.newest_first.includes(:roles), page: params[:page])
      @campaigns = @pagination.records
      @stats = ::EmailCampaigns::StatsQuery.summaries(@campaigns)
      @role_count = @project.roles.count
      @contact_count = @project.contacts.emailable.count
    end

    def show
      @stats = ::EmailCampaigns::StatsQuery.new(@campaign).call
      @preview = EmailPreview.new(campaign: @campaign, contact: EmailPreview.contact_for(@project, params[:contact_id]))
    end

    def new
      @campaign = @project.email_campaigns.new
    end

    def create
      @campaign = @project.email_campaigns.new(campaign_params)
      if @campaign.save
        redirect_to project_email_campaign_path(@project, @campaign), notice: "Email saved as a draft. Send a test, then send or schedule it."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @campaign.update(campaign_params)
        redirect_to project_email_campaign_path(@project, @campaign), notice: "Email updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @campaign.destroy!
      redirect_to project_email_campaigns_path(@project), notice: "Email deleted, with its stats.", status: :see_other
    end

    private

    def set_campaign
      @campaign = @project.email_campaigns.find(params[:id])
    end

    def require_editable
      return if @campaign.editable?

      redirect_to project_email_campaign_path(@project, @campaign), alert: "This email has been sent, so it can't be changed."
    end

    def campaign_params
      params.expect(email_campaign: [ :name, :subject, :preheader, :from_name, :reply_to, :template, :body, :audience, role_ids: [] ])
    end
  end
end
