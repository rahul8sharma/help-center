require "rails_helper"

RSpec.describe User do
  subject(:user) { build(:user) }

  describe "associations" do
    it { is_expected.to have_many(:sessions).dependent(:destroy) }
    it { is_expected.to have_many(:articles).with_foreign_key(:author_id).inverse_of(:author).dependent(:restrict_with_error) }

    it "can't be destroyed while it authors articles", :aggregate_failures do
      article = create(:article)
      expect(article.author.destroy).to be(false)
      expect(article.author.errors[:base]).to be_present
    end
  end

  describe "validations" do
    it { is_expected.to have_secure_password }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:email_address) }
    it { is_expected.to validate_uniqueness_of(:email_address).ignoring_case_sensitivity }
    it { is_expected.to allow_value("ada@example.com").for(:email_address) }
    it { is_expected.not_to allow_value("ada at example").for(:email_address) }

    it do
      expect(user).to define_enum_for(:role)
        .with_values(admin: "admin", editor: "editor")
        .backed_by_column_of_type(:string)
        .validating
    end
  end

  it "strips and downcases the email address" do
    user.email_address = "  Ada@Example.COM "
    expect(user.email_address).to eq("ada@example.com")
  end

  describe ".alphabetical" do
    it "orders by name" do
      zed = create(:user, name: "Zed")
      ada = create(:user, name: "Ada")
      expect(described_class.alphabetical).to eq([ ada, zed ])
    end
  end
end
