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

  it "copies the roles and keeps each limited article's roles", :aggregate_failures do
    role = create(:role, project: project, name: "Exhibitor", key: "exhibitor")
    create(:article, project: project, title: "Exhibitors only", audience: :restricted, roles: [ role ])

    copied_role = copy.roles.sole
    expect(copied_role).to have_attributes(name: "Exhibitor", key: "exhibitor")
    expect(copied_role.id).not_to eq(role.id)
    limited = copy.articles.find_by!(title: "Exhibitors only")
    expect(limited).to be_audience_restricted
    expect(limited.roles).to eq([ copied_role ])
    expect(copy.articles.find_by!(slug: draft.slug).roles).to be_empty
  end

  it "leaves the original untouched and copies no visitor data", :aggregate_failures do
    create(:conversation, project: project)
    copy

    expect(project.reload.articles.count).to eq(2)
    expect(project.collections.count).to eq(1)
    expect(copy.conversations).to be_empty
  end

  it "saves the form's changes" do
    copy = described_class.call(project: project, attributes: { name: "OneView EU", widget_tabs: %w[home ask] })

    expect(copy.reload).to have_attributes(name: "OneView EU", slug: "oneview-eu", widget_tabs: %w[home ask])
  end

  it "returns the unsaved copy with errors, copying nothing, when the attributes are invalid", :aggregate_failures do
    copy = nil
    expect { copy = described_class.call(project: project, attributes: { name: "" }) }
      .not_to change { [ Project.count, Collection.count, Article.count ] }

    expect(copy).to be_new_record
    expect(copy.errors[:name]).to include("can't be blank")
  end

  it "builds the copy with the injected builder" do
    builder = class_double(Projects::BuildCopy, call: Project.new(name: "Built"))
    copy = described_class.call(project: project, attributes: { name: "x" }, builder: builder)

    aggregate_failures do
      expect(builder).to have_received(:call).with(project: project, attributes: { name: "x" })
      expect(copy).to have_attributes(name: "Built", persisted?: true)
    end
  end
end
