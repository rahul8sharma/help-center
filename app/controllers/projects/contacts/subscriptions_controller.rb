module Projects
  module Contacts
    # Whether a contact gets emails: POST subscribes them again, DELETE unsubscribes them.
    class SubscriptionsController < Projects::BaseController
      before_action { @contact = @project.contacts.find(params[:contact_id]) }

      def create
        @contact.update!(unsubscribed_at: nil)
        redirect_to project_contact_path(@project, @contact), notice: "#{@contact.display_name} will get emails again."
      end

      def destroy
        @contact.update!(unsubscribed_at: Time.current) if @contact.subscribed?
        redirect_to project_contact_path(@project, @contact), notice: "#{@contact.display_name} won't get any more emails."
      end
    end
  end
end
