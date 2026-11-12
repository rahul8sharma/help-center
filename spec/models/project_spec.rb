require "rails_helper"

RSpec.describe Project do
  subject(:project) { build(:project) }

  it_behaves_like "sluggable", :name

  describe "associations" do
    it { is_expected.to have_many(:collections).dependent(:destroy) }
    it { is_expected.to have_many(:articles).dependent(:destroy) }
    it { is_expected.to have_many(:conversations).dependent(:destroy) }
    it { is_expected.to have_many(:roles).dependent(:destroy) }
    it { is_expected.to have_many(:popups).dependent(:destroy) }
    it { is_expected.to have_many(:search_queries).dependent(:delete_all) }
    it { is_expected.to have_many(:contact_requests).dependent(:delete_all) }
    it { is_expected.to have_one_attached(:logo) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }

    it "requires a unique slug", :aggregate_failures do
      create(:project, slug: "oneview")
      project.slug = "oneview"
      expect(project).not_to be_valid
      expect(project.errors[:slug]).to include("has already been taken")
    end

    it "accepts a hex brand colour" do
      project.brand_color = "#2563EB"
      expect(project).to be_valid
    end

    %w[2563eb #25e #2563eg red].each do |color|
      it "rejects the brand colour #{color.inspect}", :aggregate_failures do
        project.brand_color = color
        expect(project).not_to be_valid
        expect(project.errors[:brand_color]).to include("must be a hex colour like #2563eb")
      end
    end

    it "allows no support email" do
      project.support_email = nil
      expect(project).to be_valid
    end

    it "rejects a malformed support email", :aggregate_failures do
      project.support_email = "not-an-email"
      expect(project).not_to be_valid
      expect(project.errors[:support_email]).to include("is invalid")
    end

    describe "allowed origins" do
      it "accepts http and https origins, with or without a port" do
        project.allowed_origins = [ "https://portal.example.com", "http://localhost:3000" ]
        expect(project).to be_valid
      end

      it "accepts an empty list" do
        project.allowed_origins = []
        expect(project).to be_valid
      end

      it "lists the values that aren't origins", :aggregate_failures do
        project.allowed_origins = [ "https://ok.example.com", "ftp://files.example.com", "https://example.com/path" ]
        expect(project).not_to be_valid
        expect(project.errors[:allowed_origins]).to contain_exactly(
          "must be origins like https://portal.example.com (ftp://files.example.com, https://example.com/path)"
        )
      end
    end

    describe "logo" do
      let(:png) { Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==") }

      it "is valid without a logo", :aggregate_failures do
        expect(project.logo).not_to be_attached
        expect(project).to be_valid
      end

      it "accepts a PNG logo" do
        project.logo.attach(io: StringIO.new(png), filename: "logo.png", content_type: "image/png")
        expect(project).to be_valid
      end

      it "rejects a logo that isn't an image", :aggregate_failures do
        project.logo.attach(io: StringIO.new("just text"), filename: "logo.txt", content_type: "text/plain")
        expect(project).not_to be_valid
        expect(project.errors[:logo]).to be_present
      end
    end
  end

  describe "normalization" do
    it "strips, downcases, de-slashes, de-blanks and de-duplicates allowed origins" do
      project.allowed_origins = [ " HTTPS://Portal.Example.com/ ", "", nil, "https://portal.example.com" ]
      expect(project.allowed_origins).to eq([ "https://portal.example.com" ])
    end

    it "strips and downcases the support email" do
      project.support_email = "  Help@Example.COM "
      expect(project.support_email).to eq("help@example.com")
    end

    it "turns a blank support email into nil" do
      project.support_email = "   "
      expect(project.support_email).to be_nil
    end
  end

  describe "identity secret" do
    it "is generated when blank" do
      project.validate
      expect(project.identity_secret).to match(/\A\h{64}\z/)
    end

    it "keeps a secret that was given" do
      project.identity_secret = "kept-secret"
      project.validate
      expect(project.identity_secret).to eq("kept-secret")
    end

    it "is encrypted at rest", :aggregate_failures do
      project.save!
      expect(described_class.encrypted_attributes).to include(:identity_secret)
      expect(project.ciphertext_for(:identity_secret)).not_to eq(project.identity_secret)
      expect(project.reload.identity_secret).to match(/\A\h{64}\z/)
    end
  end

  describe ".generate_identity_secret" do
    it "returns a fresh 64-character hex string each time", :aggregate_failures do
      secret = described_class.generate_identity_secret
      expect(secret).to match(/\A\h{64}\z/)
      expect(described_class.generate_identity_secret).not_to eq(secret)
    end
  end

  it "generates a 32-character widget key on create" do
    project.save!
    expect(project.widget_key.length).to eq(32)
  end

  describe "widget tabs" do
    it "has all four tabs by default" do
      expect(described_class.new.widget_tabs).to eq(%w[home ask articles support])
    end

    it "keeps known tabs only, once each, in the widget's order" do
      project.widget_tabs = [ "", "support", "bogus", "home", "support" ]
      expect(project.widget_tabs).to eq(%w[home support])
    end

    it "requires at least one tab", :aggregate_failures do
      project.widget_tabs = [ "" ]
      expect(project).not_to be_valid
      expect(project.errors[:widget_tabs]).to include("must include at least one tab")
    end

    it "is enforced by the database too" do
      saved = create(:project)
      expect { saved.update_column(:widget_tabs, %w[bogus]) }.to raise_error(ActiveRecord::StatementInvalid, /projects_widget_tabs_check/)
    end

    it "answers whether a tab is on", :aggregate_failures do
      project.widget_tabs = %w[home ask]
      expect(project.widget_tab?("ask")).to be(true)
      expect(project.widget_tab?("support")).to be(false)
    end
  end

  describe "#allowed_origins_text" do
    it "joins the origins with newlines" do
      project.allowed_origins = [ "https://a.example.com", "https://b.example.com" ]
      expect(project.allowed_origins_text).to eq("https://a.example.com\nhttps://b.example.com")
    end

    it "is empty when there are no origins" do
      project.allowed_origins = []
      expect(project.allowed_origins_text).to eq("")
    end
  end

  describe "#allowed_origins_text=" do
    it "splits on newlines, spaces and commas" do
      project.allowed_origins_text = "https://a.example.com,\nhttps://b.example.com  https://c.example.com/\r\n"
      expect(project.allowed_origins).to eq([ "https://a.example.com", "https://b.example.com", "https://c.example.com" ])
    end

    it "clears the origins when given nil" do
      project.allowed_origins_text = nil
      expect(project.allowed_origins).to eq([])
    end
  end

  describe "scopes" do
    it ".alphabetical orders by name" do
      zulu = create(:project, name: "Zulu")
      alpha = create(:project, name: "Alpha")
      expect(described_class.alphabetical).to eq([ alpha, zulu ])
    end
  end
end
