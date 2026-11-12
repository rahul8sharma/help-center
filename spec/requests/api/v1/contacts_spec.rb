require "rails_helper"

RSpec.describe "API: contacts" do
  include_context "an API project"

  let(:now) { Time.utc(2026, 11, 12, 12, 0) }

  describe "GET /api/v1/contacts" do
    def call_api(headers, params = {}) = get(api_v1_contacts_path, headers:, params:)

    it_behaves_like "an authenticated API endpoint"

    it "lists the project's contacts, most recently seen first", :aggregate_failures do
      older = create(:contact, project: project, last_seen_at: 2.days.ago)
      newer = create(:contact, project: project, external_id: "42", name: "Ada", email: "ada@example.com", role_keys: %w[exhibitor],
                               last_seen_at: 1.hour.ago)
      create(:contact)
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"].pluck("id")).to eq([ newer.id, older.id ])
      expect(json["data"].first).to include("user_id" => "42", "name" => "Ada", "email" => "ada@example.com", "roles" => %w[exhibitor],
                                            "subscribed" => true, "unsubscribed_at" => nil)
      expect(json["meta"]).to eq("page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 2)
    end

    it "finds a contact by user id or by email", :aggregate_failures do
      ada = create(:contact, project: project, external_id: "42", email: "ada@example.com")
      create(:contact, project: project, external_id: "43", email: "bo@example.com")

      call_api(headers, user_id: "42")
      expect(json["data"].pluck("id")).to eq([ ada.id ])

      call_api(headers, email: " ADA@example.com ")
      expect(json["data"].pluck("id")).to eq([ ada.id ])

      call_api(headers, user_id: "nobody")
      expect(json["data"]).to eq([])
    end

    it "pages" do
      create_list(:contact, 3, project: project)
      call_api(headers, per_page: 2, page: 2)

      expect(json["data"].size).to eq(1)
    end
  end

  describe "GET /api/v1/contacts/:id" do
    let(:contact) { create(:contact, project: project, external_id: "42") }

    def call_api(headers, id = contact.id) = get(api_v1_contact_path(id), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "shows the contact", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"]).to include("id" => contact.id, "user_id" => "42")
    end

    it "is a 404 for an unknown contact or another project's", :aggregate_failures do
      [ 0, create(:contact).id ].each do |id|
        call_api(headers, id)

        expect(response).to have_http_status(:not_found)
        expect(json_error).to eq("status" => 404, "message" => "Not found.")
      end
    end
  end

  describe "POST /api/v1/contacts" do
    let(:fields) { { user_id: " 42 ", name: "Ada  Lovelace", email: "Ada@Example.com", roles: [ "Exhibitor", "buyer" ] } }

    def call_api(headers, params = { contact: fields }) = post(api_v1_contacts_path, headers:, params:, as: :json)

    it_behaves_like "an authenticated API endpoint"

    it "creates the contact", :aggregate_failures do
      expect { call_api(headers) }.to change(project.contacts, :count).by(1)

      contact = project.contacts.sole
      expect(response).to have_http_status(:created)
      expect(contact).to have_attributes(external_id: "42", name: "Ada Lovelace", email: "ada@example.com", role_keys: %w[buyer exhibitor],
                                         unsubscribed_at: nil, first_seen_at: nil)
      expect(json["data"]).to include("id" => contact.id, "user_id" => "42", "roles" => %w[buyer exhibitor], "subscribed" => true)
    end

    it "updates the contact with the same user id instead", :aggregate_failures do
      contact = create(:contact, project: project, external_id: "42", name: "Old", email: "old@example.com", role_keys: %w[sm])

      expect { call_api(headers, contact: { user_id: "42", name: "Ada" }) }.not_to change(Contact, :count)
      expect(response).to have_http_status(:ok)
      expect(contact.reload).to have_attributes(name: "Ada", email: "old@example.com", role_keys: %w[sm])
    end

    it "takes roles as a comma-separated string" do
      call_api(headers, contact: { user_id: "42", roles: "exhibitor, Buyer" })

      expect(project.contacts.sole.role_keys).to eq(%w[buyer exhibitor])
    end

    it "records an unsubscribe, keeping when it was first made", :aggregate_failures do
      travel_to(now) { call_api(headers, contact: { user_id: "42", unsubscribed: true }) }
      expect(project.contacts.sole.unsubscribed_at).to eq(now)

      call_api(headers, contact: { user_id: "42", unsubscribed: "true" })
      expect(project.contacts.sole.unsubscribed_at).to eq(now)
      expect(json["data"]).to include("subscribed" => false)
    end

    it "records an opt-in again" do
      create(:contact, :unsubscribed, project: project, external_id: "42")
      call_api(headers, contact: { user_id: "42", unsubscribed: false })

      expect(project.contacts.sole).to be_subscribed
    end

    it "is a 422 with the errors per field", :aggregate_failures do
      expect { call_api(headers, contact: { user_id: "42", email: "not an email", name: "a" * 121 }) }.not_to change(Contact, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error["details"]).to eq("email" => [ "is invalid" ], "name" => [ "is too long (maximum is 120 characters)" ])
    end

    it "is a 422 without a user id", :aggregate_failures do
      [ { name: "Ada" }, { user_id: " ", name: "Ada" } ].each do |contact|
        call_api(headers, contact: contact)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json_error["details"]).to include("external_id" => [ "can't be blank" ])
      end
    end

    it "is a 400 without contact fields", :aggregate_failures do
      call_api(headers, {})

      expect(response).to have_http_status(:bad_request)
      expect(json_error["message"]).to include("contact")
    end

    it "is a 400, not an error, when contact isn't an object" do
      call_api(headers, contact: "42")

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe "PATCH /api/v1/contacts/:id" do
    let(:contact) { create(:contact, project: project, external_id: "42", name: "Ada", email: "ada@example.com", role_keys: %w[sm]) }

    def call_api(headers, params = { contact: { unsubscribed: true } }) = patch(api_v1_contact_path(contact), headers:, params:, as: :json)

    it_behaves_like "an authenticated API endpoint"

    it "changes only the fields sent", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(contact.reload).to have_attributes(name: "Ada", email: "ada@example.com", role_keys: %w[sm], subscribed?: false)
      expect(json["data"]).to include("subscribed" => false)
    end

    it "changes the roles alone, or clears them", :aggregate_failures do
      call_api(headers, contact: { roles: [ "exhibitor" ] })
      expect(contact.reload.role_keys).to eq(%w[exhibitor])

      call_api(headers, contact: { roles: [] })
      expect(contact.reload.role_keys).to eq([])
    end

    it "changes the user id" do
      call_api(headers, contact: { user_id: "43" })

      expect(contact.reload.external_id).to eq("43")
    end

    it "is a 422 for an invalid change", :aggregate_failures do
      call_api(headers, contact: { email: "nope" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(contact.reload.email).to eq("ada@example.com")
    end

    it "is a 404 for another project's contact" do
      patch api_v1_contact_path(create(:contact)), headers:, params: { contact: { name: "X" } }, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE /api/v1/contacts/:id" do
    let(:contact) { create(:contact, project: project) }

    def call_api(headers) = delete(api_v1_contact_path(contact), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "deletes the contact", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:no_content)
      expect(Contact.count).to eq(0)
    end
  end
end
