require "rails_helper"

RSpec.describe ContactRequestSerializer do
  it "shows the request's fields, but not its project or conversation", :aggregate_failures do
    contact_request = create(:contact_request)
    json = described_class.call(contact_request)

    expect(json).to eq(
      "id" => contact_request.id, "name" => "Ada Lovelace", "email" => "ada@example.com",
      "message" => "I can't find my invoice.", "page_url" => "/v2/orders", "created_at" => contact_request.created_at
    )
    expect(json.keys).not_to include("project_id", "conversation_id")
  end
end
