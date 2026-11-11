# Behaviour of the Sluggable concern, shared by every model that includes it.
# `source` is the attribute the slug is generated from.
RSpec.shared_examples "sluggable" do |source|
  subject(:record) { build(factory, source => "Getting Started Guide", slug: nil) }

  let(:factory) { described_class.model_name.singular.to_sym }

  describe "slug generation" do
    it "generates the slug from #{source} when it is blank" do
      record.validate
      expect(record.slug).to eq("getting-started-guide")
    end

    it "generates the slug when it is an empty string" do
      record.slug = ""
      record.validate
      expect(record.slug).to eq("getting-started-guide")
    end

    it "keeps a slug that was given" do
      record.slug = "custom-slug"
      record.validate
      expect(record.slug).to eq("custom-slug")
    end

    it "is invalid when both the slug and #{source} are blank", :aggregate_failures do
      record.assign_attributes(source => nil)
      expect(record).not_to be_valid
      expect(record.errors[:slug]).to include("can't be blank")
    end
  end

  it "normalizes the slug" do
    record.slug = "  My-Slug  "
    expect(record.slug).to eq("my-slug")
  end

  describe "format" do
    it "accepts lowercase letters, numbers and single dashes" do
      record.slug = "release-2-notes"
      expect(record).to be_valid
    end

    %w[bad_slug -leading trailing- double--dash with.dot].each do |slug|
      it "rejects #{slug.inspect}", :aggregate_failures do
        record.slug = slug
        expect(record).not_to be_valid
        expect(record.errors[:slug]).to include("may only contain lowercase letters, numbers and dashes")
      end
    end
  end

  describe "#to_param" do
    it "returns the slug of an unsaved record" do
      record.slug = "fresh"
      expect(record.to_param).to eq("fresh")
    end

    it "returns the saved slug" do
      record.save!
      expect(record.to_param).to eq("getting-started-guide")
    end

    it "keeps returning the saved slug while an edit is invalid and unsaved", :aggregate_failures do
      record.save!
      record.slug = "not valid!"
      expect(record.save).to be(false)
      expect(record.to_param).to eq("getting-started-guide")
    end
  end
end
