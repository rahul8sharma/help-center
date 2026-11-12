module Api
  module V1
    # POST /api/v1/contact_requests: the widget's "contact the team" form, from a server.
    # Emailed to the project's support address when it has one.
    class ContactRequestsController < BaseController
      def create
        contact_request = ContactRequests::Create.call(project: @project, attributes: params.expect(contact_request: [ :name, :email, :message, :page_url ]))
        if contact_request.persisted?
          render json: { data: ContactRequestSerializer.call(contact_request) }, status: :created
        else
          render_invalid(contact_request)
        end
      end
    end
  end
end
