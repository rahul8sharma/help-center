require "rails_helper"

RSpec.describe Popup do
  subject(:popup) { build(:popup) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:popup_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:roles).through(:popup_roles) }
    it { is_expected.to have_many(:views).class_name("PopupView").dependent(:delete_all) }
    it { is_expected.to have_rich_text(:body) }

    it "deletes its roles' links and views with it, but not the roles", :aggregate_failures do
      saved = create(:popup, :restricted)
      create(:popup_view, popup: saved)

      expect { saved.destroy! }.to change(PopupRole, :count).by(-1).and change(PopupView, :count).by(-1)
      expect(Role.count).to eq(1)
    end
  end

  it_behaves_like "a role audience"

  it_behaves_like "display rules"

  describe "normalization" do
    it "squishes the title, footer text and button text", :aggregate_failures do
      popup.assign_attributes(title: "  Big   news ", footer_text: " Ask  your AE \n", link_label: "  Read   it ")
      expect(popup).to have_attributes(title: "Big news", footer_text: "Ask your AE", link_label: "Read it")
    end

    it "turns blank texts into nil", :aggregate_failures do
      popup.assign_attributes(title: "   ", footer_text: " ", link_label: "\n", link_url: "  ")
      expect(popup).to have_attributes(title: nil, footer_text: nil, link_label: nil, link_url: nil)
    end

    it "strips the link URL" do
      popup.link_url = "  https://example.com/news  "
      expect(popup.link_url).to eq("https://example.com/news")
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:title) }
    it { is_expected.to validate_length_of(:title).is_at_most(80) }
    it { is_expected.to validate_length_of(:footer_text).is_at_most(160) }

    describe "link" do
      it "is valid without a link or button text" do
        expect(popup).to be_valid
      end

      it "accepts http and https URLs with a button text up to 40 characters", :aggregate_failures do
        [ "https://example.com", "http://example.com/a?b=c#d", "HTTPS://Example.com/path" ].each do |url|
          popup.assign_attributes(link_url: url, link_label: "x" * 40)
          expect(popup).to be_valid, url
        end
      end

      it "limits the button text to 40 characters", :aggregate_failures do
        popup.assign_attributes(link_url: "https://example.com", link_label: "x" * 41)
        expect(popup).not_to be_valid
        expect(popup.errors[:link_label]).to include("is too long (maximum is 40 characters)")
      end

      it "needs a link URL for a button text", :aggregate_failures do
        popup.link_label = "Read more"
        expect(popup).not_to be_valid
        expect(popup.errors[:link_label]).to include("needs a link URL")
      end

      [ "example.com", "ftp://example.com", "javascript:alert(1)", "https://", "https:///path", "https://exa mple.com" ].each do |url|
        it "rejects the link #{url.inspect}", :aggregate_failures do
          popup.link_url = url
          expect(popup).not_to be_valid
          expect(popup.errors[:link_url]).to include("must be a full web address starting with http:// or https://")
        end
      end

      it "limits the link to 2,000 characters", :aggregate_failures do
        popup.link_url = "https://example.com/#{"a" * 1_981}"
        expect(popup).not_to be_valid
        expect(popup.errors[:link_url]).to include("is too long (maximum is 2000 characters)")

        popup.link_url = "https://example.com/#{"a" * 1_980}"
        expect(popup).to be_valid
      end
    end

    describe "body" do
      it "may be empty" do
        popup.body = nil
        expect(popup).to be_valid
      end

      it "allows up to 1,000 characters of text, not counting markup" do
        popup.body = "<p><strong>#{"a" * 1_000}</strong></p>"
        expect(popup).to be_valid
      end

      it "rejects more than 1,000 characters of text", :aggregate_failures do
        popup.body = "<p>#{"a" * 1_001}</p>"
        expect(popup).not_to be_valid
        expect(popup.errors[:body]).to include("is too long (1001 characters; the maximum is 1000)")
      end
    end
  end

  describe "database constraints" do
    let(:saved) { create(:popup) }

    {
      "popups_title_length" => { title: "x" * 81 },
      "popups_footer_text_length" => { footer_text: "x" * 161 },
      "popups_link_label_length" => { link_label: "x" * 41 },
      "popups_link_url_length" => { link_url: "https://#{"x" * 1_993}" },
      "popups_link_url_format" => { link_url: "javascript:alert(1)" },
      "popups_audience_check" => { audience: "staff" }
    }.each do |constraint, columns|
      it "enforces #{constraint}" do
        expect { saved.update_columns(columns) }.to raise_error(ActiveRecord::StatementInvalid, /#{constraint}/)
      end
    end
  end

  describe "#link_text" do
    it "is the button text when there is one" do
      popup.assign_attributes(link_url: "https://example.com", link_label: "See the schedule")
      expect(popup.link_text).to eq("See the schedule")
    end

    it "falls back to Learn more" do
      expect(popup.link_text).to eq("Learn more")
    end
  end
end
