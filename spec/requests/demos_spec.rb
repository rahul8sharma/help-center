require "rails_helper"

RSpec.describe "Widget demo page" do
  let!(:project) { create(:project, name: "OneView", allowed_origins: [ "http://www.example.com" ]) }

  it "embeds the first published project's widget with its key and colour" do
    get demo_path

    aggregate_failures do
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(src="/widget/v1/loader.js" data-key="#{project.widget_key}" data-color="#0f766e"))
      expect(response.body).to include("/v2/bill_of_lading")
      expect(response.body).not_to include("allowed origins, or the browser", "Switch")
    end
  end

  it "switches between published projects" do
    other = create(:project, name: "Analytics")
    create(:project, :unpublished, name: "Hidden")
    get demo_path(project: project.slug)

    aggregate_failures do
      expect(response.body).to include(project.widget_key, "Switch", "Analytics")
      expect(response.body).not_to include(other.widget_key, "Hidden")
    end
  end

  it "warns when this origin may not embed the widget" do
    project.update!(allowed_origins: [ "https://portal.example.com" ])
    get demo_path

    expect(response.body).to include("http://www.example.com</code> to <strong>OneView</strong>")
  end

  it "says so when nothing is published" do
    project.update!(published: false)
    get demo_path

    aggregate_failures do
      expect(response.body).to include("No project is published yet")
      expect(response.body).not_to include("loader.js")
    end
  end

  it "fakes the portal path for the loader" do
    get demo_path(as: "/v2/cart")

    expect(response.body).to include(%(data-path="/v2/cart"))
  end

  describe "identifying the visitor" do
    def identity_in(body)
      JSON.parse(CGI.unescapeHTML(body[/data-identity="([^"]*)"/, 1]))
    end

    it "signs the user id like a host server when Verified is ticked" do
      get demo_path(user_id: "42", name: "Ada", email: "", verified: "1")

      expect(identity_in(response.body)).to eq(
        "userId" => "42", "name" => "Ada", "userHash" => Widget::VerifyIdentity.user_hash(project: project, user_id: "42")
      )
    end

    it "sends an unverified claim otherwise" do
      get demo_path(user_id: "42", email: "ada@example.com")

      expect(identity_in(response.body)).to eq("userId" => "42", "email" => "ada@example.com")
    end

    it "identifies no one without a user id" do
      get demo_path(name: "Ada")

      expect(response.body).to include(%(data-identity=""))
    end
  end

  describe "the development top bar" do
    it "appears on the demo, public, admin and sign-in pages, marking the current section", :aggregate_failures do
      get demo_path
      expect(response.body).to include(%(class="dev-nav"), %(aria-current="page" href="/demo"))

      get help_center_project_path(project.slug)
      expect(response.body).to include(%(aria-current="page" href="/"))

      get new_session_path
      expect(response.body).to include(%(class="dev-nav"))

      sign_in create(:user)
      get admin_projects_path
      expect(response.body).to include(%(aria-current="page" href="/admin"))
    end

    it "is left out when the demo tools are off" do
      allow(Rails.configuration.x).to receive(:demo_tools).and_return(false)
      get help_center_project_path(project.slug)

      expect(response.body).not_to include("dev-nav")
    end
  end
end
