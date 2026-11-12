require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#brand_style" do
    it "exposes the brand colour as a CSS custom property" do
      expect(helper.brand_style(build(:project, brand_color: "#0f766e"))).to eq("--brand: #0f766e")
    end
  end
end
