require "rails_helper"

RSpec.describe "Help center collection" do
  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Ordering", description: "Buying", icon: "🛒") }

  it "lists the published articles in the collection" do
    create(:article, :published, project: project, collection: collection, title: "Live")
    create(:article, project: project, collection: collection, title: "Hidden draft")
    get help_center_collection_path(project.slug, collection)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Ordering", "Buying", "🛒", "Live")
      expect(response.body).not_to include("Hidden draft")
    end
  end

  it "says when the collection is empty" do
    plain = create(:collection, project: project, description: nil, icon: nil)
    get help_center_collection_path(project.slug, plain)

    expect(response.body).to include("No articles in this collection yet.")
  end

  it "is a 404 for another project's collection" do
    get help_center_collection_path(project.slug, create(:collection))

    expect(response).to have_http_status(:not_found)
  end
end
