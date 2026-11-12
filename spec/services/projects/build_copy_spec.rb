require "rails_helper"

RSpec.describe Projects::BuildCopy do
  let(:project) do
    create(:project, name: "OneView", description: "Portal help", brand_color: "#112233", support_email: "help@example.com",
                     allowed_origins: [ "https://portal.example.com" ], widget_tabs: %w[home support])
  end
  let(:png) { Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==") }

  it "builds an unsaved copy of the settings, named as a copy", :aggregate_failures do
    copy = described_class.call(project: project)

    expect(copy).to be_new_record
    expect(copy).to have_attributes(name: "OneView (copy)", description: "Portal help", brand_color: "#112233",
                                    support_email: "help@example.com", allowed_origins: [ "https://portal.example.com" ],
                                    widget_tabs: %w[home support])
    expect(copy.widget_key).not_to eq(project.widget_key)
    expect(copy.logo).not_to be_attached
  end

  it "starts the copy enabled, even when the original is disabled" do
    project.update!(enabled: false)

    expect(described_class.call(project: project)).to be_enabled
  end

  it "numbers the name until its slug is free" do
    create(:project, name: "OneView (copy)")
    create(:project, name: "OneView (copy 2)")

    expect(described_class.call(project: project).name).to eq("OneView (copy 3)")
  end

  it "lets the form's attributes override the defaults" do
    copy = described_class.call(project: project, attributes: { name: "OneView EU", widget_tabs: %w[ask] })

    expect(copy).to have_attributes(name: "OneView EU", widget_tabs: %w[ask], brand_color: "#112233")
  end

  context "with a logo" do
    before { project.logo.attach(io: StringIO.new(png), filename: "logo.png", content_type: "image/png") }

    it "shares the original's logo" do
      expect(described_class.call(project: project).logo.blob).to eq(project.logo.blob)
    end

    it "keeps a logo uploaded in the form instead" do
      upload = Rack::Test::UploadedFile.new(StringIO.new(png), "image/png", original_filename: "new.png")
      copy = described_class.call(project: project, attributes: { logo: upload })

      expect(copy.logo.filename.to_s).to eq("new.png")
    end
  end
end
