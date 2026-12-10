require "rails_helper"

RSpec.describe DataConnector do
  subject(:connector) { build(:data_connector) }

  it { is_expected.to belong_to(:project) }
  it { is_expected.to have_many(:queries).class_name("DataQuery").dependent(:delete_all) }
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:name).is_at_most(100) }
  it { is_expected.to define_enum_for(:kind).with_values(postgres: "postgres", api: "api").backed_by_column_of_type(:string).validating }

  it "needs a Postgres address for a database", :aggregate_failures do
    expect(build(:data_connector, connection_url: "postgresql://r:p@host:5432/db?sslmode=require")).to be_valid
    expect(build(:data_connector, connection_url: "https://portal.example.com")).not_to be_valid
    expect(build(:data_connector, connection_url: "")).not_to be_valid
  end

  it "refuses options in a database address, which could switch the role after connecting" do
    connector = build(:data_connector, connection_url: "postgres://admin@localhost/db?sslmode=require&options=-c%20role%3Dreader")

    expect(connector.tap(&:valid?).errors[:connection_url]).to include("can't set options")
  end

  it "needs a web address and a signing secret for an API", :aggregate_failures do
    expect(build(:data_connector, :api)).to be_valid
    expect(build(:data_connector, :api, connection_url: "postgres://host/db")).not_to be_valid
    expect(build(:data_connector, :api, signing_secret: "short")).not_to be_valid
    expect(build(:data_connector, :api, signing_secret: " ")).not_to be_valid
  end

  it "tidies what's typed" do
    connector.assign_attributes(name: " Portal   DB ", connection_url: " postgres://h/db ", signing_secret: " ")

    expect(connector).to have_attributes(name: "Portal DB", connection_url: "postgres://h/db", signing_secret: nil)
  end

  it "keeps the connection and secret encrypted" do
    connector = create(:data_connector, :api)
    row = described_class.connection.select_one("SELECT connection_url, signing_secret FROM data_connectors WHERE id = #{connector.id}")

    expect(row.values.join).not_to include("portal.example.com", "a-signing-secret")
  end

  it "shows the connection without its password", :aggregate_failures do
    expect(build(:data_connector, connection_url: "postgres://reader:s3cret@db.local/portal").connection_label)
      .to eq("postgres://reader:•••@db.local/portal")
    expect(build(:data_connector, connection_url: "postgres://db.local/portal?user=r&password=s3cret&sslpassword=x&sslmode=require").connection_label)
      .to eq("postgres://db.local/portal?user=r&password=•••&sslpassword=•••&sslmode=require")
    expect(build(:data_connector, :api).connection_label).to eq("https://portal.example.com/api")
  end

  it "names its kind and picks its runner", :aggregate_failures do
    api = build(:data_connector, :api)

    expect([ connector.kind_name, api.kind_name ]).to eq([ "Postgres database", "HTTP API" ])
    expect(connector.runner).to be_a(DataConnectors::Postgres)
    expect(api.runner).to be_a(DataConnectors::Api)
  end

  it "lists by name" do
    later = create(:data_connector, name: "Zeta")
    earlier = create(:data_connector, name: "Alpha")

    expect(described_class.ordered).to eq([ earlier, later ])
  end
end
