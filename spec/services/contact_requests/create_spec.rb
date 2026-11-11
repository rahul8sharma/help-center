require "rails_helper"

RSpec.describe ContactRequests::Create do
  let(:project) { create(:project, support_email: "help@example.com") }
  let(:attributes) { { name: "Ada Lovelace", email: "ada@example.com", message: "Where is my invoice?", page_url: "/v2/orders" } }

  context "with the real mailer" do
    it "saves the request and emails the support inbox" do
      request = nil

      aggregate_failures do
        expect { request = described_class.call(project:, attributes:) }
          .to have_enqueued_mail(ContactRequestMailer, :submitted)
        expect(request).to be_persisted
        expect(request).to have_attributes(project:, conversation: nil, **attributes)
      end
    end

    it "links the request to the visitor's conversation" do
      conversation = create(:conversation, project:)

      expect(described_class.call(project:, attributes:, conversation:).conversation).to eq(conversation)
    end

    it "does not email when the project has no support inbox" do
      project.update!(support_email: nil)

      aggregate_failures do
        expect { described_class.call(project:, attributes:) }.not_to have_enqueued_mail
        expect(project.contact_requests.count).to eq(1)
      end
    end

    it "returns the unsaved request without emailing when invalid" do
      request = nil

      aggregate_failures do
        expect { request = described_class.call(project:, attributes: attributes.merge(email: "nope")) }
          .not_to have_enqueued_mail
        expect(request).not_to be_persisted
        expect(request.errors).to include(:email)
      end
    end
  end

  context "with a mailer double" do
    let(:delivery) { instance_double(ActionMailer::MessageDelivery, deliver_later: nil) }
    let(:parameterized) { double("parameterized mailer", submitted: delivery) }
    let(:mailer) { class_double(ContactRequestMailer, with: parameterized) }

    it "hands the saved request to the mailer" do
      request = described_class.call(project:, attributes:, mailer:)

      aggregate_failures do
        expect(mailer).to have_received(:with).with(contact_request: request)
        expect(delivery).to have_received(:deliver_later)
      end
    end

    it "skips the mailer without a support inbox" do
      project.update!(support_email: "")

      described_class.call(project:, attributes:, mailer:)

      expect(mailer).not_to have_received(:with)
    end
  end
end
