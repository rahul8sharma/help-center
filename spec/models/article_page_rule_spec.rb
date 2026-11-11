require "rails_helper"

RSpec.describe ArticlePageRule do
  subject(:rule) { build(:article_page_rule) }

  it { is_expected.to belong_to(:article) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:path_pattern) }

    it "requires a pattern unique within the article", :aggregate_failures do
      existing = create(:article_page_rule, path_pattern: "/orders")
      rule.assign_attributes(article: existing.article, path_pattern: "/orders")
      expect(rule).not_to be_valid
      expect(rule.errors[:path_pattern]).to include("has already been taken")
    end

    it "accepts a path starting with /" do
      rule.path_pattern = "/v2/shop/*"
      expect(rule).to be_valid
    end

    [ "v2/shop", "/v2/my shop" ].each do |pattern|
      it "rejects #{pattern.inspect}", :aggregate_failures do
        rule.path_pattern = pattern
        expect(rule).not_to be_valid
        expect(rule.errors[:path_pattern]).to include("must start with / and contain no spaces")
      end
    end
  end

  it "strips the path pattern" do
    rule.path_pattern = "  /orders*  "
    expect(rule.path_pattern).to eq("/orders*")
  end

  it "builds the LIKE pattern before validation" do
    rule.path_pattern = "/v2/shop*"
    rule.validate
    expect(rule.like_pattern).to eq("/v2/shop%")
  end

  describe ".like_pattern_for" do
    it "turns * wildcards into %" do
      expect(described_class.like_pattern_for("/v2/shop*")).to eq("/v2/shop%")
    end

    it "escapes LIKE metacharacters" do
      expect(described_class.like_pattern_for("/50%_off*")).to eq("/50\\%\\_off%")
    end

    it "returns an empty pattern for nil" do
      expect(described_class.like_pattern_for(nil)).to eq("")
    end
  end
end
