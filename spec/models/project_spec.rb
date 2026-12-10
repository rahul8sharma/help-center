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
    it { is_expected.to have_many(:nps_surveys).dependent(:destroy) }
    it { is_expected.to have_many(:email_campaigns).dependent(:destroy) }
    it { is_expected.to have_many(:contacts).dependent(:delete_all) }
    it { is_expected.to have_many(:search_queries).dependent(:delete_all) }
    it { is_expected.to have_many(:contact_requests).dependent(:delete_all) }
    it { is_expected.to have_one_attached(:logo) }
    it { is_expected.to have_one(:ai_agent).dependent(:destroy) }
    it { is_expected.to have_many(:knowledge_sources).dependent(:destroy) }
    it { is_expected.to have_many(:knowledge_chunks).dependent(:delete_all) }
    it { is_expected.to have_many(:data_connectors).dependent(:destroy) }
    it { is_expected.to have_many(:data_queries).dependent(:delete_all) }
  end

  describe "#ai_agent_settings" do
    let(:project) { create(:project, name: "OneView") }

    it "is the saved AI agent" do
      agent = create(:ai_agent, project:)
      expect(project.reload.ai_agent_settings).to eq(agent)
    end

    it "is unsaved default settings named after the project until one is saved", :aggregate_failures do
      settings = project.ai_agent_settings

      expect(settings).to be_new_record
      expect(settings).to have_attributes(name: "OneView AI", enabled: false, model: AiAgent::DEFAULT_MODEL)
    end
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

      def upload(name) = { io: StringIO.new(png), filename: name, content_type: "image/png" }

      it "is removed when asked, and its file deleted", :aggregate_failures do
        project = create(:project, :with_logo)
        blob = project.logo.blob

        expect { project.update!(remove_logo: true) }.to have_enqueued_job(ActiveStorage::PurgeJob).with(blob)
        expect(project.reload.logo).not_to be_attached
      end

      it "keeps a new logo uploaded with Remove ticked" do
        project = create(:project, :with_logo)
        project.update!(logo: upload("new.png"), remove_logo: true)

        expect(project.reload.logo.filename.to_s).to eq("new.png")
      end

      it "does nothing when asked to remove a logo it doesn't have" do
        expect { create(:project).update!(remove_logo: true) }.not_to have_enqueued_job(ActiveStorage::PurgeJob)
      end

      it "keeps the file while a copy of the project still uses it", :aggregate_failures do
        project = create(:project, :with_logo)
        copy = create(:project)
        copy.logo.attach(project.logo.blob)

        expect { copy.update!(remove_logo: true) }.not_to have_enqueued_job(ActiveStorage::PurgeJob)
        expect(project.reload.logo).to be_attached
      end

      it "notes logo changes in the Activity log by file name", :aggregate_failures do
        project = Current.set(actor: Actor.staff) { create(:project, :with_logo) }
        expect(project.audit_events.sole.changeset["logo"]).to eq([ nil, "logo.svg" ])

        Current.set(actor: Actor.staff) { project.update!(logo: upload("new.png")) }
        expect(project.audit_events.newest_first.first.changeset).to eq("logo" => [ "logo.svg", "new.png" ])

        Current.set(actor: Actor.staff) { project.update!(remove_logo: true) }
        expect(project.audit_events.newest_first.first.changeset).to eq("logo" => [ "new.png", nil ])
      end

      it "logs nothing about the logo when it doesn't change" do
        project = create(:project, :with_logo)

        expect { Current.set(actor: Actor.staff) { project.update!(name: "Renamed") } }
          .to change { project.audit_events.count }.by(1)
        expect(project.audit_events.sole.changeset.keys).to eq([ "name" ])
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

  describe "API key" do
    it "is generated when blank" do
      project.validate
      expect(project.api_key).to match(/\Ahc_sk_[1-9A-HJ-NP-Za-km-z]{40}\z/)
    end

    it "keeps a key that was given" do
      project.api_key = "hc_sk_kept"
      project.validate
      expect(project.api_key).to eq("hc_sk_kept")
    end

    it "is encrypted deterministically at rest", :aggregate_failures do
      project.save!
      expect(described_class.encrypted_attributes).to include(:api_key)
      expect(described_class.type_for_attribute(:api_key)).to be_deterministic
      expect(project.ciphertext_for(:api_key)).not_to eq(project.api_key)
      expect(project.reload.api_key).to start_with("hc_sk_")
    end

    it "must be unique", :aggregate_failures do
      taken = create(:project)
      project.api_key = taken.api_key
      expect(project).not_to be_valid
      expect(project.errors[:api_key]).to include("has already been taken")
    end

    it "is unique in the database too" do
      taken = create(:project)
      other = create(:project)
      expect { other.update_column(:api_key, taken.api_key) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "has not been used when the project is new", :aggregate_failures do
      expect(project.api_key_last_used_at).to be_nil
      expect(project).not_to be_require_verified_identity
    end
  end

  describe ".generate_api_key" do
    it "returns a fresh prefixed base58 key each time", :aggregate_failures do
      key = described_class.generate_api_key
      expect(key).to match(/\Ahc_sk_[1-9A-HJ-NP-Za-km-z]{40}\z/)
      expect(described_class.generate_api_key).not_to eq(key)
    end
  end

  describe ".find_by_api_key" do
    let!(:saved) { create(:project) }

    it "finds the project the key belongs to" do
      expect(described_class.find_by_api_key(saved.api_key)).to eq(saved)
    end

    it "is nil for an unknown key with the prefix" do
      expect(described_class.find_by_api_key("hc_sk_#{"x" * 40}")).to be_nil
    end

    it "is nil, without a query, for a key without the prefix", :aggregate_failures do
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        expect(described_class.find_by_api_key(saved.api_key.delete_prefix("hc_sk_"))).to be_nil
        expect(described_class.find_by_api_key(saved.widget_key)).to be_nil
      end
      expect(queries).to be_empty
    end

    it "is nil for a nil or empty key", :aggregate_failures do
      expect(described_class.find_by_api_key(nil)).to be_nil
      expect(described_class.find_by_api_key("")).to be_nil
    end
  end

  describe "#public_id" do
    it "is the slug" do
      expect(create(:project, name: "One View").public_id).to eq("one-view")
    end
  end

  describe "#regenerate_credential!" do
    let(:saved) { create(:project, api_key_last_used_at: 1.day.ago) }
    let!(:before) { saved.slice(:widget_key, :identity_secret, :api_key, :api_key_last_used_at) }

    it "replaces the widget key only", :aggregate_failures do
      saved.regenerate_credential!("widget_key")
      saved.reload
      expect(saved.widget_key).to match(/\A\w{32}\z/)
      expect(saved.widget_key).not_to eq(before["widget_key"])
      expect(saved.slice(:identity_secret, :api_key, :api_key_last_used_at)).to eq(before.except("widget_key"))
    end

    it "replaces the identity secret only", :aggregate_failures do
      saved.regenerate_credential!(:identity_secret)
      saved.reload
      expect(saved.identity_secret).to match(/\A\h{64}\z/)
      expect(saved.identity_secret).not_to eq(before["identity_secret"])
      expect(saved.slice(:widget_key, :api_key, :api_key_last_used_at)).to eq(before.except("identity_secret"))
    end

    it "replaces the API key and forgets when the old one was used", :aggregate_failures do
      saved.regenerate_credential!("api_key")
      saved.reload
      expect(saved.api_key).to start_with("hc_sk_")
      expect(saved.api_key).not_to eq(before["api_key"])
      expect(saved.api_key_last_used_at).to be_nil
      expect(saved.slice(:widget_key, :identity_secret)).to eq(before.slice("widget_key", "identity_secret"))
    end

    it "refuses anything else", :aggregate_failures do
      expect { saved.regenerate_credential!("slug") }.to raise_error(ArgumentError, 'unknown credential "slug"')
      expect { saved.regenerate_credential!(nil) }.to raise_error(ArgumentError, "unknown credential nil")
      expect(saved.reload.slice(*before.keys)).to eq(before)
    end
  end

  describe "#record_api_use!" do
    let(:saved) { create(:project) }
    let(:now) { Time.zone.local(2026, 11, 12, 10, 0, 0) }

    it "notes the first use" do
      saved.record_api_use!(now)
      expect(saved.reload.api_key_last_used_at).to eq(now)
    end

    it "defaults to the current time" do
      travel_to(now) { saved.record_api_use! }
      expect(saved.reload.api_key_last_used_at).to eq(now)
    end

    it "doesn't write again within a minute", :aggregate_failures do
      saved.update_column(:api_key_last_used_at, now - 59.seconds)
      expect(saved.record_api_use!(now)).to be_nil
      expect(saved.reload.api_key_last_used_at).to eq(now - 59.seconds)
    end

    it "writes again once a minute has passed, without touching updated_at", :aggregate_failures do
      saved.update_column(:api_key_last_used_at, now - 1.minute)
      expect { saved.record_api_use!(now) }.not_to(change { saved.reload.updated_at })
      expect(saved.reload.api_key_last_used_at).to eq(now)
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
