require "rails_helper"

RSpec.describe "Widget contact requests" do
  include_context "a widget project"

  let(:token) { widget_token(project, name: "Ada", email: "ada@example.com") }
  let(:params) { { contact_request: { name: "Ada", email: "ada@example.com", message: "Help!" } } }

  it "prefills the form from the identified visitor" do
    get new_widget_contact_request_path(project.widget_key, token: token)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(value="Ada"), %(value="ada@example.com"))
    end
  end

  it "saves the request against the conversation, emails the team and confirms over Turbo Stream" do
    expect {
      post widget_contact_request_path(project.widget_key, token: token, path: "/v2/cart"), params: params, as: :turbo_stream
    }.to have_enqueued_mail(ContactRequestMailer, :submitted)

    request = project.contact_requests.last
    aggregate_failures do
      expect(request).to have_attributes(page_url: "/v2/cart", message: "Help!")
      expect(request.conversation.visitor_token).to eq(WidgetHelpers::VISITOR)
      expect(response.body).to include(%(target="contact_request"), "Thanks, Ada!")
    end
  end

  it "confirms on a page for a plain form post" do
    post widget_contact_request_path(project.widget_key, token: token), params: params

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Thanks, Ada!", "Message sent")
    end
  end

  it "re-renders the form with errors" do
    post widget_contact_request_path(project.widget_key, token: token), params: { contact_request: { name: "", email: "bad", message: "" } }

    aggregate_failures do
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(%(role="alert"), "Name can&#39;t be blank")
    end
  end

  it "is a 404 when the Support tab is switched off" do
    project.update!(widget_tabs: %w[home ask])
    get new_widget_contact_request_path(project.widget_key, token: token)

    expect(response).to have_http_status(:not_found)
  end
end
