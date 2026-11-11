require "rails_helper"

RSpec.describe "Factories" do
  FactoryBot.factories.each do |factory|
    it "builds a valid #{factory.name}" do
      expect(build(factory.name)).to be_valid
    end

    factory.defined_traits.map(&:name).each do |trait|
      it "builds a valid #{factory.name} with :#{trait}" do
        expect(build(factory.name, trait)).to be_valid
      end
    end
  end
end
