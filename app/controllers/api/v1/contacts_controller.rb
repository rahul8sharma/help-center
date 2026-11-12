module Api
  module V1
    # The project's contacts, who its emails go to. POST creates or updates by user_id, so a
    # server can sync its users without first looking them up. `roles` are role keys (any, not
    # only the Roles tab's); `unsubscribed` true or false records an email opt-out or opt-in.
    class ContactsController < BaseController
      ATTRIBUTES = %i[name email].freeze

      before_action :set_contact, only: %i[show update destroy]

      def index
        contacts = @project.contacts.recently_seen
        contacts = contacts.where(external_id: params[:user_id].to_s) if params[:user_id]
        contacts = contacts.where(email: params[:email].to_s.strip.downcase) if params[:email]
        render_page(contacts) { |contact| ContactSerializer.call(contact) }
      end

      def show
        render json: { data: ContactSerializer.call(@contact) }
      end

      def create
        user_id = contact_params[:user_id].to_s.strip
        contact = @project.contacts.find_or_initialize_by(external_id: user_id)
        save(contact, contact.new_record? ? :created : :ok)
      end

      def update
        save(@contact, :ok)
      end

      def destroy
        @contact.destroy!
        head :no_content
      end

      private

      def set_contact
        @contact = @project.contacts.find(params[:id])
      end

      def save(contact, status)
        contact.assign_attributes(contact_params.slice(*ATTRIBUTES))
        contact.external_id = contact_params[:user_id] if contact_params.key?(:user_id)
        contact.role_keys = role_keys(params[:contact][:roles]) unless params[:contact][:roles].nil?
        apply_unsubscribed(contact)
        if contact.save
          render json: { data: ContactSerializer.call(contact) }, status: status
        else
          render_invalid(contact)
        end
      end

      def apply_unsubscribed(contact)
        return unless contact_params.key?(:unsubscribed)

        unsubscribed = ActiveModel::Type::Boolean.new.cast(contact_params[:unsubscribed])
        contact.unsubscribed_at = unsubscribed ? contact.unsubscribed_at || Time.current : nil
      end

      # Not params.expect: a change of roles alone permits no attribute, which expect would reject as missing.
      def contact_params
        @contact_params ||= begin
          contact = params[:contact]
          raise ActionController::ParameterMissing, :contact unless contact.is_a?(ActionController::Parameters) && contact.present?

          contact.permit(:user_id, :unsubscribed, *ATTRIBUTES)
        end
      end
    end
  end
end
