require "rails_helper"

RSpec.describe Contact do
  subject(:contact) { build(:contact) }

  let(:project) { create(:project, name: "OneView") }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:email_deliveries) }

    it "keeps its deliveries, without it, when deleted", :aggregate_failures do
      delivery = create(:email_delivery)

      expect { delivery.contact.destroy! }.not_to change(EmailDelivery, :count)
      expect(delivery.reload.contact_id).to be_nil
    end
  end

  describe "normalization" do
    it "trims the user id, squishes the name and lowercases the email", :aggregate_failures do
      contact.assign_attributes(external_id: "  42 ", name: "  Ada   Lovelace ", email: " Ada@Example.COM ")
      expect(contact).to have_attributes(external_id: "42", name: "Ada Lovelace", email: "ada@example.com")
    end

    it "turns a blank name and email into nil" do
      contact.assign_attributes(name: "  ", email: " ")
      expect(contact).to have_attributes(name: nil, email: nil)
    end

    it "keeps role keys as they are signed: trimmed, lowercased, valid, unique and sorted" do
      contact.role_keys = [ " Exhibitor ", "buyer", "exhibitor", "not|valid" ]
      expect(contact.role_keys).to eq(%w[buyer exhibitor])
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:external_id) }
    it { is_expected.to validate_length_of(:external_id).is_at_most(255) }
    it { is_expected.to validate_uniqueness_of(:external_id).scoped_to(:project_id) }
    it { is_expected.to validate_length_of(:name).is_at_most(described_class::NAME_LIMIT) }

    it "needs no email, but a valid one when given", :aggregate_failures do
      expect(build(:contact, email: nil)).to be_valid

      contact.email = "not an email"
      expect(contact).not_to be_valid
      expect(contact.errors[:email]).to include("is invalid")

      contact.email = "#{"a" * 250}@example.com"
      expect(contact).not_to be_valid
      expect(contact.errors[:email]).to include("is too long (maximum is 255 characters)")
    end

    it "lets two projects have the same user id" do
      create(:contact, external_id: "42")

      expect(build(:contact, external_id: "42")).to be_valid
    end
  end

  describe "database constraints" do
    let(:saved) { create(:contact) }

    it "enforces the user id length" do
      expect { saved.update_columns(external_id: "") }.to raise_error(ActiveRecord::StatementInvalid, /contacts_external_id_length/)
    end

    it "enforces the name length" do
      expect { saved.update_columns(name: "a" * 121) }.to raise_error(ActiveRecord::StatementInvalid, /contacts_name_length/)
    end

    it "enforces the email format" do
      expect { saved.update_columns(email: "no-at-sign") }.to raise_error(ActiveRecord::StatementInvalid, /contacts_email_format/)
    end

    it "enforces the email length" do
      expect { saved.update_columns(email: "#{"a" * 250}@example.com") }.to raise_error(ActiveRecord::StatementInvalid, /contacts_email_format/)
    end

    it "keeps one contact per user id in a project" do
      create(:contact, project: project, external_id: "42")

      expect { build(:contact, project: project, external_id: "42").save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe ".recently_seen" do
    it "orders by last seen, never seen last, then newest first" do
      older = create(:contact, last_seen_at: 2.days.ago)
      never = create(:contact, last_seen_at: nil)
      recent = create(:contact, last_seen_at: 1.hour.ago)
      tied_at = 1.day.ago
      tied_first = create(:contact, last_seen_at: tied_at)
      tied_second = create(:contact, last_seen_at: tied_at)

      expect(described_class.recently_seen).to eq([ recent, tied_second, tied_first, older, never ])
    end
  end

  describe ".emailable" do
    it "is the contacts with an email address who haven't unsubscribed" do
      emailable = create(:contact)
      create(:contact, :without_email)
      create(:contact, :unsubscribed)

      expect(described_class.emailable).to eq([ emailable ])
    end
  end

  describe ".with_any_role" do
    let!(:exhibitor) { create(:contact, role_keys: %w[exhibitor]) }
    let!(:both) { create(:contact, role_keys: %w[buyer exhibitor]) }

    before { create(:contact, role_keys: []) }

    it "finds the contacts with any of the keys", :aggregate_failures do
      expect(described_class.with_any_role(%w[exhibitor])).to contain_exactly(exhibitor, both)
      expect(described_class.with_any_role("buyer")).to contain_exactly(both)
      expect(described_class.with_any_role(%w[buyer sm])).to contain_exactly(both)
    end

    it "finds nobody for no keys", :aggregate_failures do
      expect(described_class.with_any_role([])).to be_empty
      expect(described_class.with_any_role(nil)).to be_empty
    end
  end

  describe ".matching" do
    let!(:ada) { create(:contact, name: "Ada Lovelace", email: "ada@example.com", external_id: "u-1") }
    let!(:grace) { create(:contact, name: "Grace Hopper", email: "grace@navy.example", external_id: "100%") }

    it "finds a term in the name, email or user id, ignoring case", :aggregate_failures do
      expect(described_class.matching("lovelace")).to eq([ ada ])
      expect(described_class.matching(" NAVY ")).to eq([ grace ])
      expect(described_class.matching("u-1")).to eq([ ada ])
    end

    it "treats LIKE wildcards literally", :aggregate_failures do
      expect(described_class.matching("%")).to eq([ grace ])
      expect(described_class.matching("_")).to be_empty
    end
  end

  describe ".sample" do
    it "is an unsaved sample person of the project", :aggregate_failures do
      sample = described_class.sample(project)

      expect(sample).to be_new_record
      expect(sample).to have_attributes(project: project, external_id: "12345", name: "Alex Morgan", email: "alex.morgan@example.com",
                                        role_keys: [])
    end
  end

  describe "names" do
    it "splits the name into first and last", :aggregate_failures do
      contact.name = "Ada King Lovelace"
      expect(contact.first_name).to eq("Ada")
      expect(contact.last_name).to eq("King Lovelace")
    end

    it "has no last name for a single name", :aggregate_failures do
      contact.name = "Ada"
      expect(contact.first_name).to eq("Ada")
      expect(contact.last_name).to be_nil
    end

    it "has neither without a name", :aggregate_failures do
      contact.name = nil
      expect(contact.first_name).to be_nil
      expect(contact.last_name).to be_nil
    end
  end

  describe "#display_name" do
    it "is the name, else the email, else the user id", :aggregate_failures do
      expect(build(:contact, name: "Ada", email: "ada@example.com").display_name).to eq("Ada")
      expect(build(:contact, name: nil, email: "ada@example.com").display_name).to eq("ada@example.com")
      expect(build(:contact, name: nil, email: nil, external_id: "42").display_name).to eq("User 42")
    end
  end

  describe "#subscribed?" do
    it "is true until they unsubscribe", :aggregate_failures do
      expect(build(:contact)).to be_subscribed
      expect(build(:contact, :unsubscribed)).not_to be_subscribed
    end
  end

  describe "#roles" do
    it "is the project's roles they have, by name" do
      buyer = create(:role, project: project, name: "Buyer", key: "buyer")
      exhibitor = create(:role, project: project, name: "Exhibitor", key: "exhibitor")
      create(:role, project: project, name: "Manager", key: "sm")
      create(:role, name: "Elsewhere", key: "exhibitor")

      expect(build(:contact, project: project, role_keys: %w[exhibitor buyer unknown]).roles).to eq([ buyer, exhibitor ])
    end
  end

  describe "audit log" do
    it "names the contact as it's shown" do
      project
      Current.set(actor: Actor.api) { create(:contact, project: project, name: nil, email: "ada@example.com") }

      expect(AuditEvent.sole).to have_attributes(auditable_type: "Contact", auditable_label: "ada@example.com", action: "created")
    end
  end
end
