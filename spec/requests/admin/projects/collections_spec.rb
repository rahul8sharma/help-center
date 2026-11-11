require "rails_helper"

RSpec.describe "Admin collections" do
  include_context "signed in as an editor"

  let(:project) { create(:project) }
  let!(:collection) { create(:collection, project: project, name: "Ordering", description: "Buying things") }

  it "lists collections with article counts" do
    create_list(:article, 2, project: project, collection: collection)
    get admin_project_collections_path(project)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Ordering", "Buying things", "<td>2</td>")
    end
  end

  it "says when there are none" do
    collection.destroy!
    get admin_project_collections_path(project)

    expect(response.body).to include("No collections yet.")
  end

  it "renders the new form" do
    get new_admin_project_collection_path(project)

    expect(response.body).to include("Icon (an emoji)")
  end

  it "creates a collection" do
    expect { post admin_project_collections_path(project), params: { collection: { name: "Shipping", position: 2 } } }
      .to change(project.collections, :count).by(1)
    expect(response).to redirect_to(admin_project_collections_path(project))
  end

  it "re-renders the new form with errors" do
    post admin_project_collections_path(project), params: { collection: { name: "" } }

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "renders the edit form" do
    get edit_admin_project_collection_path(project, collection)

    expect(response.body).to include("Ordering")
  end

  it "updates a collection" do
    patch admin_project_collection_path(project, collection), params: { collection: { name: "Orders" } }

    aggregate_failures do
      expect(response).to redirect_to(admin_project_collections_path(project))
      expect(collection.reload.name).to eq("Orders")
    end
  end

  it "re-renders the edit form with errors" do
    patch admin_project_collection_path(project, collection), params: { collection: { slug: "Not A Slug!" } }

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "deletes a collection" do
    expect { delete admin_project_collection_path(project, collection) }.to change(Collection, :count).by(-1)
    expect(response).to redirect_to(admin_project_collections_path(project))
  end
end
