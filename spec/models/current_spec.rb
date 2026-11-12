require "rails_helper"

RSpec.describe Current do
  it "has no actor by default" do
    expect(described_class.actor).to be_nil
  end

  it "holds the actor for the duration of a block", :aggregate_failures do
    described_class.set(actor: Actor.api) do
      expect(described_class.actor).to eq(Actor.api)
    end
    expect(described_class.actor).to be_nil
  end
end
