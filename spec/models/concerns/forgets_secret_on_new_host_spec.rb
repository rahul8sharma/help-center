require "rails_helper"

RSpec.describe ForgetsSecretOnNewHost do
  let(:agent) { create(:ai_agent, endpoint_url: "https://models.example.com/v1", api_key: "sk-saved") }

  it "keeps the secret when the address stays on the same host", :aggregate_failures do
    agent.update!(endpoint_url: "https://models.example.com/v2", name: "Renamed")
    expect(agent.reload.api_key).to eq("sk-saved")
  end

  it "clears the secret when the address moves to another scheme, host or port", :aggregate_failures do
    [ "https://evil.example.com/v1", "http://models.example.com/v1", "https://models.example.com:8443/v1" ].each do |url|
      agent.update!(endpoint_url: "https://models.example.com/v1", api_key: "sk-saved")
      agent.update!(endpoint_url: url)
      expect(agent.reload.api_key).to be_nil, url
    end
  end

  it "keeps a new secret typed with the new address" do
    agent.update!(endpoint_url: "https://other.example.com/v1", api_key: "sk-new")

    expect(agent.reload.api_key).to eq("sk-new")
  end

  it "makes an API connector ask for its signing secret again", :aggregate_failures do
    connector = create(:data_connector, :api)

    expect(connector.update(connection_url: "https://elsewhere.example.com/api")).to be(false)
    expect(connector.errors[:signing_secret]).to include("can't be blank")
  end

  it "has no origin for an address that can't be parsed", :aggregate_failures do
    expect(described_class.origin("http://exa mple.com")).to be_nil
    expect(described_class.origin("https://a.example:1/x")).to eq([ "https", "a.example", 1 ])
  end

  it "doesn't touch a new record's secret" do
    expect(create(:ai_agent, api_key: "sk-1").api_key).to eq("sk-1")
  end
end
