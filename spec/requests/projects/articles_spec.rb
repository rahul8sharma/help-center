require "rails_helper"

RSpec.describe "Project articles" do
  let(:project) { create(:project) }
  let(:collection) { create(:collection, project: project, name: "Ordering") }
  let!(:draft) { create(:article, project: project, title: "Draft one", collection: collection) }
  let!(:published) { create(:article, :published, project: project, title: "Live one") }

  describe "GET index" do
    it "lists every article" do
      get project_articles_path(project)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Draft one", "Live one", "Ordering")
      end
    end

    it "filters by status" do
      get project_articles_path(project, status: "published")

      aggregate_failures do
        expect(response.body).to include("Live one")
        expect(response.body).not_to include("Draft one")
      end
    end

    it "ignores an unknown status" do
      get project_articles_path(project, status: "bogus")

      expect(response.body).to include("Draft one", "Live one")
    end

    it "says when nothing matches" do
      get project_articles_path(project, status: "archived")

      expect(response.body).to include("No archived articles.")
    end

    describe "pagination" do
      before { create_list(:article, 10, :published, project: project) }

      it "shows 10 per page, with links that keep the status filter", :aggregate_failures do
        get project_articles_path(project, status: "published", page: 2)

        assert_select "tbody tr", count: 1
        assert_select "nav[aria-label=Pagination]", text: /Showing 11–11 of 11 articles/
        assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_articles_path(project, status: "published")
        assert_select "nav[aria-label=Pagination] a[aria-label='Page 1']"
        assert_select "nav[aria-label=Pagination] [aria-current=page]", text: "2"
        assert_select "nav[aria-label=Pagination] a[rel=next]", count: 0
      end

      it "links the first page to the next one" do
        get project_articles_path(project)

        assert_select "nav[aria-label=Pagination] a[rel=next][href=?]", project_articles_path(project, page: 2)
      end
    end

    it "shows the count without page links when everything fits on one page", :aggregate_failures do
      get project_articles_path(project)

      assert_select "nav[aria-label=Pagination]", text: /Showing 1–2 of 2 articles/
      assert_select "nav[aria-label=Pagination] a", count: 0
    end

    it "is a 404 for an unknown project" do
      get project_articles_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET show" do
    it "previews a draft with a Publish button" do
      get project_article_path(project, draft)

      aggregate_failures do
        expect(response.body).to include("Draft one", "Some helpful words.", "Publish", "Never")
        expect(response.body).not_to include("Unpublish")
      end
    end

    it "offers Unpublish for a published article" do
      get project_article_path(project, published)

      expect(response.body).to include("Unpublish")
    end

    it "is a 404 for another project's article" do
      get project_article_path(project, create(:article))

      expect(response).to have_http_status(:not_found)
    end
  end

  it "renders the editor for a new article, as a draft for everyone", :aggregate_failures do
    get new_project_article_path(project)

    expect(response.body).to include("trix-editor", "Ordering")
    assert_select "select[name='article[status]'] option[selected][value=draft]"
    assert_select "select[name='article[status]'] option", count: 3
    assert_select "input[type=radio][name='article[audience]'][value=everyone][checked]"
  end

  it "points to the Roles tab, with Specific roles off, while the project has no roles", :aggregate_failures do
    get new_project_article_path(project)

    assert_select "input[type=radio][value=restricted][disabled]"
    assert_select "a[href=?]", project_roles_path(project), text: "Roles"
    assert_select "input[name='article[role_ids][]'][type=checkbox]", count: 0
  end

  it "offers the project's roles to choose from", :aggregate_failures do
    create(:role, project: project, name: "Exhibitor")
    get new_project_article_path(project)

    assert_select "input[type=radio][value=restricted]:not([disabled])"
    assert_select "label", text: /Exhibitor/
    assert_select "input[name='article[role_ids][]'][type=checkbox]", count: 1
  end

  describe "POST create with status and roles" do
    let(:role) { create(:role, project: project, name: "Exhibitor") }

    it "publishes straight away for the chosen roles", :aggregate_failures do
      post project_articles_path(project), params: { article: { title: "For exhibitors", status: "published", audience: "restricted", role_ids: [ "", role.id ] } }

      article = project.articles.find_by!(slug: "for-exhibitors")
      expect(article).to be_published
      expect(article.published_at).to be_present
      expect(article.roles).to eq([ role ])
      expect(flash[:notice]).to eq("Article published.")
    end

    it "saves an archived article" do
      post project_articles_path(project), params: { article: { title: "Old", status: "archived" } }

      expect(flash[:notice]).to eq("Article saved as archived.")
    end

    it "asks for a role when limited to roles without any", :aggregate_failures do
      post project_articles_path(project), params: { article: { title: "Nobody", audience: "restricted", role_ids: [ "" ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Roles must include at least one role, or show the article to everyone")
    end

    it "shows who can see each article in the list and on its page", :aggregate_failures do
      roles = %w[Admin Exhibitor Zulu].map { |name| create(:role, project: project, name: name) }
      limited = create(:article, project: project, title: "Limited", audience: :restricted, roles: roles)
      create(:role, project: project, name: "Unused")
      get project_articles_path(project)

      assert_select "tr", text: /Limited/ do
        assert_select "li.chip", text: "Admin"
        assert_select "li.chip", text: "Exhibitor"
        assert_select "li.chip[title=Zulu]", text: "+1 more"
      end
      assert_select "tr", text: /Draft one/ do
        assert_select ".chip", text: "Everyone"
      end

      project.roles.find_by!(name: "Unused").destroy!
      get project_article_path(project, limited)
      assert_select ".chip[title='Admin, Exhibitor, Zulu']", text: "All roles (3)"
    end

    it "lists the roles of an article for some of them", :aggregate_failures do
      create(:role, project: project, name: "Other")
      limited = create(:article, project: project, title: "Limited", audience: :restricted, roles: [ role ])
      get project_article_path(project, limited)

      assert_select "ul[aria-label=Roles] li", text: "Exhibitor"
    end

    it "flags a limited article whose roles were all deleted" do
      limited = create(:article, project: project, title: "Orphan", audience: :restricted, roles: [ role ])
      role.destroy!
      get project_article_path(project, limited)

      expect(response.body).to include("No roles: hidden")
    end
  end

  describe "POST create" do
    let(:params) { { article: { title: "How to pay", summary: "Pay", body: "<p>Card</p>", collection_id: collection.id } } }

    it "saves a draft in its collection" do
      expect { post project_articles_path(project), params: params }.to change(Article, :count).by(1)

      article = project.articles.find_by!(slug: "how-to-pay")
      aggregate_failures do
        expect(response).to redirect_to(project_article_path(project, article))
        expect(article).to be_draft
        expect(article.collection).to eq(collection)
      end
    end

    it "re-renders the form with errors" do
      post project_articles_path(project), params: { article: { title: "" } }

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("to fix:")
      end
    end
  end

  it "renders the edit form" do
    get edit_project_article_path(project, draft)

    expect(response.body).to include("Draft one")
  end

  describe "PATCH update" do
    it "updates the article" do
      patch project_article_path(project, draft), params: { article: { title: "Renamed" } }

      aggregate_failures do
        expect(response).to redirect_to(project_article_path(project, draft.reload))
        expect(draft.title).to eq("Renamed")
      end
    end

    it "re-renders the form with errors" do
      patch project_article_path(project, draft), params: { article: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "deletes the article" do
    expect { delete project_article_path(project, draft) }.to change(Article, :count).by(-1)
    expect(response).to redirect_to(project_articles_path(project))
  end
end
