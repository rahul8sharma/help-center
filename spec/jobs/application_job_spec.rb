require "rails_helper"

RSpec.describe ApplicationJob do
  it "is the base for the app's Active Job jobs" do
    expect(described_class.superclass).to eq(ActiveJob::Base)
  end
end
