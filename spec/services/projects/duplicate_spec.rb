require "rails_helper"

RSpec.describe Projects::Duplicate do
  let(:project) do
    create(:project, name: "OneView", description: "Portal help", brand_color: "#112233",
                     support_email: "help@example.com", allowed_origins: [ "https://portal.example.com" ])
  end
  let!(:collection) { create(:collection, project: project, name: "Ordering", icon: "🛒", position: 2) }
  let!(:published) do
    create(:article, :published, project: project, collection: collection, title: "Paying", summary: "Card or invoice",
                                 body: "<p>Pay by <strong>card</strong>.</p>", position: 3)
  end
  let!(:draft) { create(:article, project: project, title: "Loose draft") }

  subject(:copy) { described_class.call(project: project) }

  it "copies the settings under a new name, with its own widget key and identity secret", :aggregate_failures do
    expect(copy).to be_persisted
    expect(copy).to have_attributes(name: "OneView (copy)", slug: "oneview-copy", description: "Portal help", brand_color: "#112233",
                                    support_email: "help@example.com", allowed_origins: [ "https://portal.example.com" ])
    expect(copy.widget_key).to be_present
    expect(copy.widget_key).not_to eq(project.widget_key)
    expect(copy.identity_secret).to match(/\A\h{64}\z/)
    expect(copy.identity_secret).not_to eq(project.identity_secret)
    expect(copy.logo).not_to be_attached
  end

  it "copies the collections and articles, keeping each article's collection, status and body", :aggregate_failures do
    copied_collection = copy.collections.sole
    expect(copied_collection).to have_attributes(name: "Ordering", slug: collection.slug, icon: "🛒", position: 2)
    expect(copied_collection.id).not_to eq(collection.id)

    paying = copy.articles.find_by!(slug: published.slug)
    expect(paying).to have_attributes(title: "Paying", summary: "Card or invoice", status: "published",
                                      published_at: published.published_at, position: 3, collection: copied_collection)
    expect(paying.body.to_s).to include("Pay by <strong>card</strong>.")
    expect(paying.body_plain).to eq("Pay by card.")
    expect(copy.articles.find_by!(slug: draft.slug)).to have_attributes(status: "draft", collection: nil)
  end

  it "leaves the original untouched and copies no visitor data", :aggregate_failures do
    create(:conversation, project: project)
    copy

    expect(project.reload.articles.count).to eq(2)
    expect(project.collections.count).to eq(1)
    expect(copy.conversations).to be_empty
  end

  it "numbers further copies so each gets a free slug", :aggregate_failures do
    first = described_class.call(project: project)
    second = described_class.call(project: project)

    expect([ first.name, second.name ]).to eq([ "OneView (copy)", "OneView (copy 2)" ])
    expect(second.slug).to eq("oneview-copy-2")
  end

  it "shares the original's logo" do
    project.logo.attach(io: StringIO.new(Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==")),
                        filename: "logo.png", content_type: "image/png")

    expect(copy.logo.blob).to eq(project.logo.blob)
  end
end
