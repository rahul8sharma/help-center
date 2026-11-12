require "rails_helper"

RSpec.describe ArticleSerializer do
  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Badges") }
  let(:article) do
    create(:article, :published, project: project, collection: collection, title: "Print your badge",
                                 body: "<p>Use the <strong>kiosk</strong>.</p>", audience: :restricted,
                                 roles: [ create(:role, project: project, key: "visitor"), create(:role, project: project, key: "exhibitor") ])
  end

  it "summarizes the article, with its role keys sorted" do
    expect(described_class.call(article)).to eq(
      id: "print-your-badge", title: "Print your badge", summary: "A short summary.", status: "published",
      collection: "badges", audience: "restricted", roles: %w[exhibitor visitor],
      published_at: article.published_at, updated_at: article.updated_at
    )
  end

  it "adds the body as sanitized HTML and as text with full: true", :aggregate_failures do
    full = described_class.call(article, full: true)

    expect(full).to include(described_class.call(article))
    expect(full).to include(body_html: "<p>Use the <strong>kiosk</strong>.</p>", body_text: "Use the kiosk.")
  end

  it "shows no collection, roles or publication date for a loose draft for everyone" do
    draft = create(:article, project: project, collection: nil)

    expect(described_class.call(draft)).to include(collection: nil, audience: "everyone", roles: [], status: "draft", published_at: nil)
  end
end
