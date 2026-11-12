module Widget
  class ContactRequestsController < BaseController
    requires_tab "support"
    rate_limit to: 5, within: 10.minutes, only: :create, with: -> { head :too_many_requests }

    def new
      @contact_request = @project.contact_requests.new(name: @widget_session.name, email: @widget_session.email)
    end

    def create
      conversation = OpenConversation.call(project: @project, session: @widget_session, page_url: page_path)
      @contact_request = ContactRequests::Create.call(project: @project, conversation: conversation, attributes: contact_request_params.merge(page_url: page_path))

      if @contact_request.persisted?
        render :create
      else
        render :new, status: :unprocessable_content
      end
    end

    private

    def contact_request_params
      params.expect(contact_request: [ :name, :email, :message ])
    end
  end
end
