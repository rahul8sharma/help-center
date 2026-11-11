module ContactRequests
  # Saves a "contact the team" request and emails the project's support inbox.
  # Returns the record; check `persisted?` for validation failures.
  class Create < ApplicationService
    def initialize(project:, attributes:, conversation: nil, mailer: ContactRequestMailer)
      @project = project
      @attributes = attributes
      @conversation = conversation
      @mailer = mailer
    end

    def call
      request = @project.contact_requests.new(@attributes.merge(conversation: @conversation))
      return request unless request.save

      @mailer.with(contact_request: request).submitted.deliver_later if @project.support_email.present?
      request
    end
  end
end
