# A contact as the REST API shows it. `user_id` is the id your site gave them.
class ContactSerializer
  def self.call(contact)
    {
      id: contact.id, user_id: contact.external_id, name: contact.name, email: contact.email, roles: contact.role_keys,
      subscribed: contact.subscribed?, unsubscribed_at: contact.unsubscribed_at, first_seen_at: contact.first_seen_at,
      last_seen_at: contact.last_seen_at, created_at: contact.created_at, updated_at: contact.updated_at
    }
  end
end
