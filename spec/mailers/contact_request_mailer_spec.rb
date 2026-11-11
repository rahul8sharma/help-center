require "rails_helper"

RSpec.describe ContactRequestMailer do
  subject(:mail) { described_class.with(contact_request:).submitted }

  let(:project) { create(:project, name: "OneView", support_email: "help@oneview.example") }

  def parts = { html: mail.html_part.body.decoded, text: mail.text_part.body.decoded }

  context "with a page and a conversation" do
    let(:conversation) { create(:conversation, project:) }
    let(:contact_request) do
      create(:contact_request, project:, conversation:, name: "Ada Lovelace", email: "ada@example.com",
                               message: "Where is my invoice?", page_url: "/v2/orders")
    end
    let(:conversation_url) { "http://example.com/admin/projects/#{project.slug}/conversations/#{conversation.id}" }

    it "goes to the support inbox, replying to the visitor" do
      aggregate_failures do
        expect(mail.to).to eq([ "help@oneview.example" ])
        expect(mail.from).to eq([ "no-reply@help-center.localhost" ])
        expect(mail[:reply_to].value).to eq("Ada Lovelace <ada@example.com>")
        expect(mail.subject).to eq("[OneView] Help request from Ada Lovelace")
      end
    end

    it "includes the message, the page and a link to the conversation in both parts" do
      parts.each do |format, body|
        aggregate_failures(format.to_s) do
          expect(body).to include("Ada Lovelace", "ada@example.com", "OneView", "Where is my invoice?")
          expect(body).to include("They were on:", "/v2/orders")
          expect(body).to include(conversation_url)
        end
      end
    end
  end

  context "without a page or a conversation" do
    let(:contact_request) { create(:contact_request, project:, page_url: nil, conversation: nil) }

    it "leaves the page and conversation out of both parts" do
      parts.each do |format, body|
        aggregate_failures(format.to_s) do
          expect(body).to include(contact_request.message)
          expect(body).not_to include("They were on")
          expect(body).not_to include("conversation")
        end
      end
    end
  end

  it "requires a contact request" do
    expect { described_class.with({}).submitted.message }.to raise_error(KeyError)
  end
end
