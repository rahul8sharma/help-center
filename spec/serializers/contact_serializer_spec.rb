require "rails_helper"

RSpec.describe ContactSerializer do
  it "shows the contact with the user id the site gave them, but not its project", :aggregate_failures do
    contact = create(:contact, external_id: "42", name: "Ada", email: "ada@example.com", role_keys: %w[exhibitor],
                               first_seen_at: 1.day.ago, unsubscribed_at: 1.hour.ago)
    json = described_class.call(contact)

    expect(json).to eq(
      id: contact.id, user_id: "42", name: "Ada", email: "ada@example.com", roles: %w[exhibitor], subscribed: false,
      unsubscribed_at: contact.unsubscribed_at, first_seen_at: contact.first_seen_at, last_seen_at: contact.last_seen_at,
      created_at: contact.created_at, updated_at: contact.updated_at
    )
    expect(json.keys).not_to include(:project_id, :external_id)
  end

  it "says a contact who never unsubscribed is subscribed" do
    expect(described_class.call(build(:contact))).to include(subscribed: true, unsubscribed_at: nil)
  end
end
