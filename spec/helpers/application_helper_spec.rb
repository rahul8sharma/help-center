require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#project_logo_path" do
    it "is the logo's own path, without the page's default URL options", :aggregate_failures do
      project = create(:project, :with_logo)
      allow(helper).to receive(:default_url_options).and_return(token: "visitor-token")

      expect(helper.project_logo_path(project)).to start_with("/rails/active_storage/blobs/redirect/").and end_with("/logo.svg")
    end
  end

  describe "#brand_style" do
    it "exposes the brand colour as a CSS custom property" do
      expect(helper.brand_style(build(:project, brand_color: "#0f766e"))).to eq("--brand: #0f766e")
    end
  end

  describe "#text_color_on" do
    it "puts white text on dark colours", :aggregate_failures do
      expect(helper.text_color_on("#0f766e")).to eq("#ffffff")
      expect(helper.text_color_on("#000000")).to eq("#ffffff")
    end

    it "puts dark text on light colours", :aggregate_failures do
      expect(helper.text_color_on("#fde047")).to eq("#111827")
      expect(helper.text_color_on("#FFFFFF")).to eq("#111827")
    end
  end
end
