require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#brand_style" do
    it "exposes the brand colour as a CSS custom property" do
      expect(helper.brand_style(build(:project, brand_color: "#0f766e"))).to eq("--brand: #0f766e")
    end
  end

  describe "#dev_nav_links" do
    def current_label_for(path)
      helper.request.path = path
      helper.dev_nav_links.select(&:last).map(&:first)
    end

    it "links the public site, admin and widget demo" do
      expect(helper.dev_nav_links.map { |label, path, _| [ label, path ] })
        .to eq([ [ "Public site", "/" ], [ "Admin", "/admin" ], [ "Widget demo", "/demo" ] ])
    end

    it "marks the section the current page belongs to", :aggregate_failures do
      expect(current_label_for("/oneview/articles/x")).to eq([ "Public site" ])
      expect(current_label_for("/admin/projects/oneview")).to eq([ "Admin" ])
      expect(current_label_for("/demo")).to eq([ "Widget demo" ])
      expect(current_label_for("/session/new")).to eq([])
    end
  end
end
