require "rails_helper"

RSpec.describe Ai::Answer do
  let(:project) { create(:project) }
  let(:agent) { create(:ai_agent, project:) }
  let!(:article) { create(:article, :published, project:, title: "Finding your booth") }
  let(:booth) { create(:data_query, data_connector: create(:data_connector, project:), name: "My booth") }
  let(:client) { instance_double(Ai::Client) }
  let(:runner) { class_double(DataConnectors::Run, call: [ { "booth_number" => "B12" } ]) }

  before do
    allow(client).to receive(:stream) { |_messages, &block| [ "Your booth ", "is B12. " ].each { |piece| block&.call(piece) }.join }
    allow(client).to receive(:complete).and_return({ lookups: [ "lookup_#{booth.id}" ] }.to_json)
  end

  def answer(user_id: nil, **options, &block)
    described_class.call(agent:, question: "Where is my booth?", user_id:, client:, runner:, **options, &block)
  end

  it "answers from the knowledge found, streaming the text", :aggregate_failures do
    pieces = []
    result = answer(history: [ { role: "user", content: "Hi" } ]) { |piece| pieces << piece }

    expect(result).to have_attributes(text: "Your booth is B12.", articles: [ article ], chunks: [], lookups: [])
    expect(pieces).to eq([ "Your booth ", "is B12. " ])
    expect(client).to have_received(:stream) do |messages|
      expect(messages[1]).to eq(role: "user", content: "Hi")
      expect(messages.last[:content]).to include("Finding your booth")
      expect(messages.last[:content]).not_to include("YOUR ACCOUNT")
    end
  end

  it "never reads data for a visitor who isn't verified", :aggregate_failures do
    booth
    answer(user_id: "  ")

    expect(client).not_to have_received(:complete)
    expect(runner).not_to have_received(:call)
  end

  it "reads the lookups the model picks, for the verified user only", :aggregate_failures do
    result = answer(user_id: "42")

    expect(runner).to have_received(:call).with(query: booth, user_id: "42")
    expect(result.lookups).to eq([ described_class::Lookup.new(query: booth, rows: [ { "booth_number" => "B12" } ], error: nil) ])
    expect(client).to have_received(:stream) { |messages| expect(messages.last[:content]).to include(%(YOUR ACCOUNT:\n## My booth)) }
  end

  it "only offers enabled lookups of this project" do
    booth.update!(enabled: false)
    create(:data_query, name: "Elsewhere")

    answer(user_id: "42")

    expect(client).not_to have_received(:complete)
  end

  it "notes a lookup that fails and still answers" do
    allow(runner).to receive(:call).and_raise(DataConnectors::Error, "timeout")

    expect(answer(user_id: "42").lookups.sole).to have_attributes(rows: [], error: "timeout")
  end

  it "uses the agent's own client by default" do
    allow(agent).to receive(:client).and_return(client)

    expect(described_class.call(agent:, question: "booth").text).to eq("Your booth is B12.")
  end
end
