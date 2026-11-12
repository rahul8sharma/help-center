# A contact request as the REST API shows it.
class ContactRequestSerializer
  def self.call(contact_request)
    contact_request.slice(:id, :name, :email, :message, :page_url, :created_at)
  end
end
