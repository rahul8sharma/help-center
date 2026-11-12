require "rails_helper"

RSpec.describe "API: contact requests" do
  include_context "an API project"

  let(:fields) { { name: "Ada Lovelace", email: " Ada@Example.com ", message: "Where is my order?", page_url: "/v2/orders" } }

  def call_api(headers, params = { contact_request: fields }) = post(api_v1_contact_requests_path, headers:, params:, as: :json)

  it_behaves_like "an authenticated API endpoint"

  describe "POST /api/v1/contact_requests" do
    it "saves the request and emails the support address", :aggregate_failures do
      expect { call_api(headers) }.to change(project.contact_requests, :count).by(1)
        .and have_enqueued_mail(ContactRequestMailer, :submitted)

      contact_request = project.contact_requests.last
      expect(response).to have_http_status(:created)
      expect(json["data"]).to include(
        "id" => contact_request.id, "name" => "Ada Lovelace", "email" => "ada@example.com",
        "message" => "Where is my order?", "page_url" => "/v2/orders"
      )
      expect(contact_request.conversation).to be_nil
    end

    it "saves without emailing when the project has no support address", :aggregate_failures do
      project.update!(support_email: nil)

      expect { call_api(headers) }.to change(ContactRequest, :count).by(1)
      expect(ContactRequestMailer).not_to have_been_enqueued
      expect(response).to have_http_status(:created)
    end

    it "ignores fields it doesn't take" do
      call_api(headers, contact_request: fields.merge(project_id: create(:project).id, conversation_id: 1))

      expect(ContactRequest.last).to have_attributes(project: project, conversation_id: nil)
    end

    it "is a 422 with the errors per field", :aggregate_failures do
      expect { call_api(headers, contact_request: { name: "", email: "nope", message: "" }) }
        .not_to change(ContactRequest, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_error).to eq(
        "status" => 422,
        "message" => "Name can't be blank, Email is invalid, and Message can't be blank",
        "details" => { "name" => [ "can't be blank" ], "email" => [ "is invalid" ], "message" => [ "can't be blank" ] }
      )
      expect(ContactRequestMailer).not_to have_been_enqueued
    end

    it "takes the fields unwrapped from a JSON body, as Rails wraps them in contact_request" do
      expect { call_api(headers, fields) }.to change(project.contact_requests, :count).by(1)
    end

    it "is a 400 for an empty body", :aggregate_failures do
      call_api(headers, {})

      expect(response).to have_http_status(:bad_request)
      expect(json_error).to include("status" => 400, "message" => a_string_including("contact_request"))
    end

    it "is a 400 for form fields without contact_request" do
      post api_v1_contact_requests_path, headers:, params: fields

      expect(response).to have_http_status(:bad_request)
    end
  end
end
