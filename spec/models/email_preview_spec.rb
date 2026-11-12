require "rails_helper"

RSpec.describe EmailPreview do
  let(:project) { create(:project, name: "OneView", support_email: "help@example.com") }
  let(:contact) { create(:contact, project: project, name: "Ada Lovelace", email: "ada@example.com") }
  let(:campaign) do
    create(:email_campaign, project: project, from_name: "The OneView team", subject: %(Hi {{first_name | fallback: "there"}}),
                            preheader: "News for {{name}}", body: "<div>Hello {{first_name}}</div>")
  end

  subject(:preview) { described_class.new(campaign: campaign, contact: contact) }

  describe ".contact_choices" do
    it "is the project's most recently seen emailable contacts, up to the limit", :aggregate_failures do
      recent = create(:contact, project: project, last_seen_at: 1.hour.ago)
      older = create(:contact, project: project, last_seen_at: 1.day.ago)
      create(:contact, :unsubscribed, project: project)
      create(:contact, :without_email, project: project)
      create(:contact)

      expect(described_class.contact_choices(project)).to eq([ recent, older ])
      stub_const("EmailPreview::CONTACT_CHOICES", 1)
      expect(described_class.contact_choices(project)).to eq([ recent ])
    end
  end

  describe ".contact_for" do
    it "finds the project's contact by id" do
      expect(described_class.contact_for(project, contact.id.to_s)).to eq(contact)
    end

    it "is the sample without an id, or for an unknown or another project's contact", :aggregate_failures do
      [ nil, "", "0", create(:contact).id ].each do |id|
        chosen = described_class.contact_for(project, id)
        expect(chosen).to be_new_record
        expect(chosen.name).to eq("Alex Morgan")
      end
    end
  end

  it "is the email as the contact gets it", :aggregate_failures do
    expect(preview.subject).to eq("Hi Ada")
    expect(preview.preheader).to eq("News for Ada Lovelace")
    expect(preview.to).to eq("ada@example.com")
    expect(preview.from_address).to eq("no-reply@help-center.localhost")
    expect(preview.html).to include("Hello Ada", "News for Ada Lovelace")
  end

  it "is sent to the sample address for a contact with no email", :aggregate_failures do
    nameless = described_class.new(campaign: campaign, contact: build(:contact, project: project, name: nil, email: nil))

    expect(nameless.subject).to eq("Hi there")
    expect(nameless.to).to be_nil
    expect(nameless.html).to include("Hello ")
  end

  describe "#unknown_variables" do
    it "lists the unknown names in the subject, preheader and body, once each" do
      campaign.assign_attributes(subject: "{{frist_name}}", preheader: "{{plan}}", body: "<div>{{frist_name}} {{company}}</div>")

      expect(preview.unknown_variables).to eq(%w[frist_name plan company])
    end

    it "is empty for an email still being written" do
      expect(described_class.new(campaign: project.email_campaigns.new, contact: contact).unknown_variables).to eq([])
    end
  end

  describe "#recipient_count and #skipped_count" do
    it "counts who it goes to and who in its audience it can't", :aggregate_failures do
      contact
      create(:contact, :unsubscribed, project: project)

      expect(preview.recipient_count).to eq(1)
      expect(preview.skipped_count).to eq(1)
    end
  end
end
