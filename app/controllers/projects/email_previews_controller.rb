module Projects
  # The live preview beside the email form: the form posts here as staff type (the
  # email-preview Stimulus controller) and gets the preview back as a Turbo Stream. Nothing is
  # saved; the email is built afresh from the form, so editing a saved one never touches it.
  class EmailPreviewsController < BaseController
    def create
      campaign = @project.email_campaigns.new(preview_params.except(:role_ids))
      campaign.roles = @project.roles.where(id: preview_params[:role_ids])
      preview = EmailPreview.new(campaign:, contact: EmailPreview.contact_for(@project, params[:contact_id]))
      render turbo_stream: turbo_stream.replace("email_preview", partial: "projects/email_campaigns/preview", locals: { preview: })
    end

    private

    def preview_params
      @preview_params ||= params.fetch(:email_campaign, {}).permit(:name, :subject, :preheader, :from_name, :reply_to, :template, :body, :audience, role_ids: [])
    end
  end
end
