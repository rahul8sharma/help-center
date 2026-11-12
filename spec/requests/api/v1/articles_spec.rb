require "rails_helper"

RSpec.describe "API: articles" do
  include_context "an API project"

  def ids = json["data"].pluck("id")

  describe "GET /api/v1/articles" do
    def call_api(headers, params = {}) = get(api_v1_articles_path, headers:, params:)

    it_behaves_like "an authenticated API endpoint"

    context "with articles of every status" do
      let!(:published) { create(:article, :published, project: project, title: "Beta", position: 1) }
      let!(:first) { create(:article, :published, project: project, title: "Alpha", position: 1) }
      let!(:draft) { create(:article, project: project, title: "Draft", position: 0) }
      let!(:archived) { create(:article, :archived, project: project, title: "Old", position: 0) }

      before { create(:article, :published, project: create(:project)) }

      it "lists the published articles in order, as summaries", :aggregate_failures do
        call_api(headers)

        expect(response).to have_http_status(:ok)
        expect(ids).to eq(%w[alpha beta])
        expect(json["data"].first.keys).to match_array(%w[id title summary status collection audience roles published_at updated_at])
        expect(json["meta"]).to eq("page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 2)
      end

      {
        "draft" => %w[draft], "published" => %w[alpha beta], "archived" => %w[old], "all" => %w[draft old alpha beta]
      }.each do |status, expected|
        it "lists #{status} articles with status=#{status}" do
          call_api(headers, status: status)

          expect(ids).to eq(expected)
        end
      end

      [ "deleted", "" ].each do |status|
        it "is a 400 for status=#{status.inspect}", :aggregate_failures do
          call_api(headers, status: status)

          expect(response).to have_http_status(:bad_request)
          expect(json_error).to eq("status" => 400, "message" => "status must be one of draft, published, archived, all")
        end
      end
    end

    describe "the collection filter" do
      let(:badges) { create(:collection, project: project, name: "Badges") }
      let!(:in_badges) { create(:article, :published, project: project, collection: badges, title: "Print a badge") }

      before { create(:article, :published, project: project, title: "Loose") }

      it "lists the articles of one collection, by its id", :aggregate_failures do
        call_api(headers, collection: "badges")

        expect(ids).to eq([ in_badges.slug ])
        expect(json["data"].first["collection"]).to eq("badges")
      end

      it "ignores a blank collection" do
        call_api(headers, collection: "")

        expect(ids).to contain_exactly("print-a-badge", "loose")
      end

      it "is a 404 for an unknown collection or another project's", :aggregate_failures do
        create(:collection, name: "Elsewhere")
        [ "missing", "elsewhere" ].each do |collection|
          call_api(headers, collection: collection)

          expect(response).to have_http_status(:not_found)
          expect(json_error).to eq("status" => 404, "message" => "Not found.")
        end
      end
    end

    describe "the roles filter" do
      let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
      let(:buyer) { create(:role, project: project, key: "buyer") }

      before do
        create(:article, :published, project: project, title: "Everyone")
        create(:article, :published, project: project, title: "Exhibitors", audience: :restricted, roles: [ exhibitor ])
        create(:article, :published, project: project, title: "Buyers", audience: :restricted, roles: [ buyer ])
      end

      it "lists every article, whoever it is for, without roles", :aggregate_failures do
        call_api(headers)

        expect(ids).to contain_exactly("everyone", "exhibitors", "buyers")
        expect(json["data"].find { |article| article["id"] == "buyers" }).to include("audience" => "restricted", "roles" => [ "buyer" ])
      end

      it "lists only what those roles may see, from a comma-separated list" do
        call_api(headers, roles: " Exhibitor ,unknown")

        expect(ids).to contain_exactly("everyone", "exhibitors")
      end

      it "takes an array of role keys too" do
        call_api(headers, roles: %w[exhibitor buyer])

        expect(ids).to contain_exactly("everyone", "exhibitors", "buyers")
      end

      it "lists only everyone's articles for an empty roles param" do
        call_api(headers, roles: "")

        expect(ids).to eq([ "everyone" ])
      end
    end

    describe "paging" do
      before { create_list(:article, 5, :published, project: project) }

      it "pages with page and per_page", :aggregate_failures do
        call_api(headers, page: 2, per_page: 2)

        expect(json["data"].size).to eq(2)
        expect(json["meta"]).to eq("page" => 2, "per_page" => 2, "total_pages" => 3, "total_count" => 5)
      end

      it "shows the last page for a page past the end" do
        call_api(headers, page: 9, per_page: 2)

        expect(json["meta"]).to include("page" => 3)
      end

      it "keeps per_page between 1 and 100", :aggregate_failures do
        call_api(headers, per_page: 0)
        expect(json["meta"]).to include("per_page" => 1, "total_pages" => 5)

        call_api(headers, per_page: 1_000)
        expect(json["meta"]).to include("per_page" => 100, "total_pages" => 1)

        call_api(headers, per_page: "lots")
        expect(json["meta"]).to include("per_page" => 1)
      end

      it "has one empty page when there is nothing to list" do
        call_api(headers, status: "archived")

        expect(json).to eq("data" => [], "meta" => { "page" => 1, "per_page" => 25, "total_pages" => 1, "total_count" => 0 })
      end
    end
  end

  describe "GET /api/v1/articles/:id" do
    let(:collection) { create(:collection, project: project, name: "Badges") }
    let(:article) do
      create(:article, :published, project: project, collection: collection, title: "Print a badge",
                                   body: "<p>Use the <strong>kiosk</strong>.<script>x()</script></p>")
    end

    def call_api(headers, slug = article.slug) = get(api_v1_article_path(slug), headers:)

    it_behaves_like "an authenticated API endpoint"

    it "shows the article with its body", :aggregate_failures do
      call_api(headers)

      expect(response).to have_http_status(:ok)
      expect(json["data"]).to include(
        "id" => "print-a-badge", "title" => "Print a badge", "collection" => "badges", "status" => "published",
        "body_html" => "<p>Use the <strong>kiosk</strong>.x()</p>", "body_text" => "Use the kiosk."
      )
    end

    it "shows an article of any status" do
      draft = create(:article, project: project, title: "Unfinished", collection: nil)
      call_api(headers, draft.slug)

      expect(json["data"]).to include("id" => "unfinished", "status" => "draft", "collection" => nil)
    end

    it "is a 404 for an unknown article or another project's", :aggregate_failures do
      create(:article, :published, title: "Elsewhere")
      [ "missing", "elsewhere" ].each do |slug|
        call_api(headers, slug)

        expect(response).to have_http_status(:not_found)
        expect(json_error["message"]).to eq("Not found.")
      end
    end
  end
end
