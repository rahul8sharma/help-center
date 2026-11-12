require "rails_helper"

RSpec.describe WidgetHelper do
  describe "#widget_icon" do
    it "draws the named icon as a decorative stroke SVG", :aggregate_failures do
      svg = Nokogiri::HTML5.fragment(helper.widget_icon("home")).at_css("svg")

      expect(svg.to_h).to include("viewBox" => "0 0 24 24", "class" => "size-5", "fill" => "none",
                                  "stroke" => "currentColor", "aria-hidden" => "true")
      expect(svg.at_css("path")["d"]).to eq(described_class::WIDGET_ICONS.fetch("home"))
    end

    it "takes the classes to size it" do
      expect(helper.widget_icon("send", "size-4 rotate-90")).to include(%(class="size-4 rotate-90"))
    end

    it "has an icon for every widget tab" do
      expect(described_class::WIDGET_ICONS.keys).to include(*Project::WIDGET_TABS.keys)
    end

    it "raises for an unknown icon" do
      expect { helper.widget_icon("rocket") }.to raise_error(KeyError)
    end
  end
end
