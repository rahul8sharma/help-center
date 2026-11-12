module Projects
  # Contacts: the people the project's sites have identified (Contacts::Track) or its server
  # has sent (the REST API), who emails go to. Searchable, filterable by role and by whether
  # they can be emailed.
  class ContactsController < BaseController
    PER_PAGE = 20
    EMAIL_FILTERS = { "subscribed" => "Subscribed", "unsubscribed" => "Unsubscribed", "no_email" => "No email address" }.freeze

    before_action :set_contact, only: %i[show destroy]

    def index
      @pagination = Pagination.new(filtered_contacts, page: params[:page], per_page: PER_PAGE)
      @contacts = @pagination.records
      @role_names = @project.roles.pluck(:key, :name).to_h
      @total = @project.contacts.count
    end

    def show
      @deliveries = @contact.email_deliveries.includes(:email_campaign).order(id: :desc).limit(50)
      @role_names = @project.roles.pluck(:key, :name).to_h
    end

    def destroy
      @contact.destroy!
      redirect_to project_contacts_path(@project), notice: "#{@contact.display_name} deleted. They're added again if your site identifies them.", status: :see_other
    end

    private

    def set_contact
      @contact = @project.contacts.find(params[:id])
    end

    def filtered_contacts
      contacts = @project.contacts.recently_seen
      contacts = contacts.matching(params[:q]) if params[:q].present?
      contacts = contacts.with_any_role(params[:role]) if params[:role].present?
      case params[:email]
      when "subscribed" then contacts.emailable
      when "unsubscribed" then contacts.where.not(unsubscribed_at: nil)
      when "no_email" then contacts.where(email: nil)
      else contacts
      end
    end
  end
end
