require "rails_helper"

RSpec.describe "Project collections" do
  let(:project) { create(:project) }
  let!(:collection) { create(:collection, project: project, name: "Ordering", description: "Buying things") }

  it "lists collections with article counts" do
    create_list(:article, 2, project: project, collection: collection)
    get project_collections_path(project)

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Ordering", "Buying things")
      expect(response.body).to match(%r{<td[^>]*>2</td>})
    end
  end

  it "shows 10 collections per page", :aggregate_failures do
    create_list(:collection, 10, project: project, position: 1)
    get project_collections_path(project, page: 2)

    assert_select "tbody tr", count: 1
    assert_select "nav[aria-label=Pagination]", text: /Showing 11–11 of 11 collections/
    assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_collections_path(project)
  end

  it "says when there are none" do
    collection.destroy!
    get project_collections_path(project)

    expect(response.body).to include("No collections yet.")
  end

  it "renders the new form" do
    get new_project_collection_path(project)

    expect(response.body).to include("Icon (an emoji)")
  end

  it "creates a collection" do
    expect { post project_collections_path(project), params: { collection: { name: "Shipping", position: 2 } } }
      .to change(project.collections, :count).by(1)
    expect(response).to redirect_to(project_collections_path(project))
  end

  it "re-renders the new form with errors" do
    post project_collections_path(project), params: { collection: { name: "" } }

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "renders the edit form" do
    get edit_project_collection_path(project, collection)

    expect(response.body).to include("Ordering")
  end

  it "updates a collection" do
    patch project_collection_path(project, collection), params: { collection: { name: "Orders" } }

    aggregate_failures do
      expect(response).to redirect_to(project_collections_path(project))
      expect(collection.reload.name).to eq("Orders")
    end
  end

  it "re-renders the edit form with errors" do
    patch project_collection_path(project, collection), params: { collection: { slug: "Not A Slug!" } }

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "deletes a collection" do
    expect { delete project_collection_path(project, collection) }.to change(Collection, :count).by(-1)
    expect(response).to redirect_to(project_collections_path(project))
  end

  it "is a 404 for another project's collection" do
    get edit_project_collection_path(project, create(:collection))

    expect(response).to have_http_status(:not_found)
  end
end
