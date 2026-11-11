class ContactRequestMailer < ApplicationMailer
  # Sent to the project's support inbox; replying goes straight to the visitor.
  def submitted
    @contact_request = params.fetch(:contact_request)
    @project = @contact_request.project

    mail(
      to: @project.support_email,
      reply_to: email_address_with_name(@contact_request.email, @contact_request.name),
      subject: "[#{@project.name}] Help request from #{@contact_request.name}"
    )
  end
end
