require "rails_helper"

RSpec.describe Ai::PickLookups do
  let(:booth) { create(:data_query, name: "My booth", description: "The visitor's booth.") }
  let(:orders) { create(:data_query, name: "My orders", description: "The visitor's orders.") }
  let(:client) { instance_double(Ai::Client) }

  def pick(reply, queries: [ booth, orders ])
    allow(client).to receive(:complete).and_return(reply)
    described_class.call(client:, question: "Where is my booth?", queries:)
  end

  it "returns the lookups the model names, once each, in its order", :aggregate_failures do
    reply = { lookups: [ "lookup_#{orders.id}", "lookup_#{booth.id}", "lookup_#{orders.id}" ] }.to_json

    expect(pick(reply)).to eq([ orders, booth ])
    expect(client).to have_received(:complete) do |messages, schema:|
      expect(messages.first[:content]).to include("- lookup_#{booth.id}: My booth. The visitor's booth.")
      expect(messages.last).to eq(role: "user", content: "Where is my booth?")
      expect(schema.dig(:properties, :lookups, :items, :enum)).to eq([ "lookup_#{booth.id}", "lookup_#{orders.id}" ])
    end
  end

  it "ignores anything not on the list", :aggregate_failures do
    expect(pick({ lookups: [ "lookup_999", 7, "SELECT * FROM users", "lookup_#{booth.id}" ] }.to_json)).to eq([ booth ])
    expect(pick({ other: [] }.to_json)).to eq([])
    expect(pick([ "lookup_#{booth.id}" ].to_json)).to eq([])
    expect(pick("not json")).to eq([])
  end

  it "doesn't ask the model when there are no lookups" do
    expect(pick("{}", queries: [])).to eq([])
    expect(client).not_to have_received(:complete)
  end
end
