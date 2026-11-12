require "rails_helper"

RSpec.describe CollectionSerializer do
  it "shows the collection with the article count it is given" do
    collection = create(:collection, name: "Getting Started", position: 2)

    expect(described_class.call(collection, article_count: 7)).to eq(
      id: "getting-started", name: "Getting Started", description: "Articles about this topic.", icon: "📦",
      position: 2, article_count: 7
    )
  end
end
