require "rails_helper"

RSpec.describe "Help center home pages" do
  describe "GET /" do
    it "lists published projects only" do
      create(:project, name: "OneView", description: "Portal help")
      create(:project, :unpublished, name: "Secret")
      get root_path

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("OneView", "Portal help")
        expect(response.body).not_to include("Secret")
      end
    end

    it "says when there are none" do
      get root_path

      expect(response.body).to include("There are no help centers yet.")
    end
  end

  describe "GET /:project_slug" do
    let(:project) { create(:project, name: "OneView", description: "Portal help", brand_color: "#abcdef") }

    it "shows the collections that have published articles, and uncategorised articles" do
      ordering = create(:collection, project: project, name: "Ordering")
      create(:collection, project: project, name: "Empty one")
      create(:article, :published, project: project, collection: ordering)
      create(:article, project: project, collection: create(:collection, project: project, name: "Drafts only"))
      create(:article, :published, project: project, title: "Loose article")
      get help_center_project_path(project.slug)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Ordering", "1 article", "More articles", "Loose article", "--brand: #abcdef", "Portal help")
        expect(response.body).not_to include("Empty one", "Drafts only")
      end
    end

    it "titles uncategorised articles 'Articles' when there are no collections" do
      create(:article, :published, project: project, title: "Loose article")
      get help_center_project_path(project.slug)

      expect(response.body).to include("<h2 class=\"section__title\">Articles</h2>")
    end

    it "says when nothing is published" do
      get help_center_project_path(project.slug)

      expect(response.body).to include("No articles have been published yet.")
    end

    it "shows the logo and support link" do
      project.logo.attach(io: StringIO.new(%(<svg xmlns="http://www.w3.org/2000/svg"/>)), filename: "logo.svg", content_type: "image/svg+xml")
      get help_center_project_path(project.slug)

      aggregate_failures do
        expect(response.body).to include("site-header__logo", "mailto:support@example.com")
      end
    end

    it "is a 404 for an unpublished project" do
      get help_center_project_path(create(:project, :unpublished).slug)

      expect(response).to have_http_status(:not_found)
    end
  end
end
