require "rails_helper"

RSpec.describe DataConnectors::Run do
  it "runs the lookup on its connector's runner for the user", :aggregate_failures do
    query = build(:data_query)
    runner = instance_double(DataConnectors::Postgres, run: [ { "a" => "1" } ])
    allow(query.data_connector).to receive(:runner).and_return(runner)

    expect(described_class.call(query:, user_id: "42")).to eq([ { "a" => "1" } ])
    expect(runner).to have_received(:run).with(query, "42")
  end
end
