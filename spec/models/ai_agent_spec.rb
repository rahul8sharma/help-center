require "rails_helper"

RSpec.describe AiAgent do
  subject(:agent) { build(:ai_agent) }

  it { is_expected.to belong_to(:project) }
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:name).is_at_most(60) }
  it { is_expected.to validate_presence_of(:model) }
  it { is_expected.to validate_length_of(:model).is_at_most(100) }
  it { is_expected.to validate_length_of(:guidance).is_at_most(2_000) }
  it { is_expected.to define_enum_for(:tone).with_values(friendly: "friendly", neutral: "neutral", professional: "professional").backed_by_column_of_type(:string).validating }

  it "defaults to Phi-4-mini on this machine's Ollama, off, friendly and using articles" do
    expect(described_class.new).to have_attributes(endpoint_url: "http://localhost:11434/v1", model: "phi4-mini", enabled: false,
                                                   tone: "friendly", use_articles: true, guidance: "")
  end

  it "tidies what's typed", :aggregate_failures do
    agent.assign_attributes(name: "  OneView   AI ", model: " phi4-mini ", endpoint_url: " http://host:11434/v1/ ", api_key: "  ", guidance: " Be kind. ")

    expect(agent).to have_attributes(name: "OneView AI", model: "phi4-mini", endpoint_url: "http://host:11434/v1", api_key: nil, guidance: "Be kind.")
  end

  it "needs a web address for the model server", :aggregate_failures do
    expect(build(:ai_agent, endpoint_url: "https://models.example.com")).to be_valid
    [ "localhost:11434", "ftp://host/v1", "http://", "http://host /v1" ].each do |url|
      expect(build(:ai_agent, endpoint_url: url)).not_to be_valid, url
    end
  end

  it "keeps the API key encrypted" do
    agent.update!(api_key: "sk-secret")

    expect(described_class.connection.select_value("SELECT api_key FROM ai_agents WHERE id = #{agent.id}")).not_to include("sk-secret")
  end

  it "is one per project" do
    create(:ai_agent, project: agent.project)

    expect { create(:ai_agent, project: agent.project) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "builds a client for its server and model" do
    allow(Ai::Client).to receive(:new).and_call_original
    agent.api_key = "sk-1"
    agent.client

    expect(Ai::Client).to have_received(:new).with(endpoint_url: agent.endpoint_url, model: "phi4-mini", api_key: "sk-1")
  end

  it "names the stream a visitor's answers come on" do
    expect(described_class.stream_for(agent.project, "abc")).to eq([ agent.project, :ai_answers, "abc" ])
  end
end
