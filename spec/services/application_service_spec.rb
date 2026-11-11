require "rails_helper"

RSpec.describe ApplicationService do
  let(:service_class) do
    Class.new(described_class) do
      def initialize(left, right:)
        @left = left
        @right = right
      end

      def call = [ @left, @right ]
    end
  end

  describe ".call" do
    it "builds the service with the given arguments and runs it" do
      expect(service_class.call(1, right: 2)).to eq([ 1, 2 ])
    end
  end
end
