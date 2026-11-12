require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "accepts connections" do
    connect "/cable"

    expect(connection).to be_a(described_class)
  end
end
