require "rails_helper"

RSpec.describe ApplicationService do
  let(:service_class) do
    Class.new(described_class) do
      def initialize(left, right:)
        @left = left
        @right = right
      end

      def call = block_given? ? yield(@left, @right) : [ @left, @right ]
    end
  end

  describe ".call" do
    it "builds the service with the given arguments and runs it" do
      expect(service_class.call(1, right: 2)).to eq([ 1, 2 ])
    end

    it "passes a block to the run, not to the constructor" do
      expect(service_class.call(1, right: 2) { |left, right| left + right }).to eq(3)
    end
  end
end
