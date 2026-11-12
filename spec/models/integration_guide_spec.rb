require "rails_helper"

RSpec.describe IntegrationGuide do
  subject(:guide) { described_class.new(project: project, base_url: "https://help.example.com") }

  let(:project) { create(:project, brand_color: "#123abc") }
  let(:all_code) do
    [ *guide.install.values, guide.identify, *guide.user_hash.values, *guide.api.values, *guide.endpoints.map(&:curl) ]
  end

  it "exposes its project and base URL", :aggregate_failures do
    expect(guide.project).to eq(project)
    expect(guide.base_url).to eq("https://help.example.com")
  end

  describe "#install" do
    it "has a snippet per platform" do
      expect(guide.install.keys).to eq([ "HTML", "React", "Next.js", "Vue", "Angular", "Rails" ])
    end

    it "fills in the loader URL, widget key and brand colour everywhere", :aggregate_failures do
      guide.install.each do |language, code|
        expect(code).to include("https://help.example.com/widget/v1/loader.js"), language
        expect(code).to include(project.widget_key), language
        expect(code).to include("#123abc"), language
        expect(code).not_to include("{{"), language
      end
    end

    it "gives the HTML tag in full" do
      expect(guide.install["HTML"]).to include(
        %(<script src="https://help.example.com/widget/v1/loader.js" data-key="#{project.widget_key}" data-color="#123abc" async></script>)
      )
    end

    it "leaves the templates untouched" do
      guide.install
      expect(described_class::INSTALL["HTML"]).to include("{{BASE_URL}}", "{{WIDGET_KEY}}", "{{COLOR}}")
    end
  end

  describe "#identify" do
    it "is the identify call, with a userHash from the server", :aggregate_failures do
      expect(guide.identify).to eq(described_class::IDENTIFY)
      expect(guide.identify).to include('HelpCenter("identify", {', "userHash", "roles")
    end
  end

  describe "#user_hash" do
    it "has a snippet per server language, each reading the secret from the environment", :aggregate_failures do
      expect(guide.user_hash.keys).to eq([ "Ruby", "Node.js", "Python", "PHP", "Java", "C#", "Go" ])
      guide.user_hash.each do |language, code|
        expect(code).to include("HELP_CENTER_IDENTITY_SECRET"), language
      end
    end

    # The Ruby snippet must compute what Widget::VerifyIdentity checks.
    it "computes the same hash as the widget verifies", :aggregate_failures do
      stub_const("ENV", ENV.to_h.merge("HELP_CENTER_IDENTITY_SECRET" => project.identity_secret))
      sandbox = Object.new
      sandbox.instance_eval(guide.user_hash["Ruby"])

      expect(sandbox.help_center_user_hash(42)).to eq(Widget::VerifyIdentity.user_hash(project:, user_id: "42"))
      expect(sandbox.help_center_user_hash(42, [ " Exhibitor", "buyer", "exhibitor" ]))
        .to eq(Widget::VerifyIdentity.user_hash(project:, user_id: "42", roles: %w[buyer exhibitor]))
    end
  end

  describe "#api" do
    it "has a snippet per language, filled in with the base URL and reading the key from the environment", :aggregate_failures do
      expect(guide.api.keys).to eq([ "curl", "JavaScript", "Python", "Ruby", "PHP", "Java", "C#", "Go" ])
      guide.api.each do |language, code|
        expect(code).to include("https://help.example.com/"), language
        expect(code).to include("api/v1/articles/search"), language
        expect(code).to include("HELP_CENTER_API_KEY"), language
        expect(code).not_to include("{{"), language
      end
    end
  end

  describe "#endpoints" do
    let(:endpoints) { guide.endpoints.index_by { |endpoint| [ endpoint.verb, endpoint.path ] } }

    it "lists every route of the REST API", :aggregate_failures do
      expect(guide.endpoints).to all(be_a(described_class::Endpoint))
      expect(guide.endpoints.size).to eq(described_class::ENDPOINTS.size)
      api_routes = Rails.application.routes.routes.filter_map do |route|
        path = route.path.spec.to_s.delete_suffix("(.:format)")
        # PUT duplicates PATCH; the catch-all *path answers unknown paths (Api::V1::MissingController).
        [ route.verb, path.sub(":slug", ":id") ] if path.start_with?("/api/v1/") && route.verb != "PUT" && !path.include?("*path")
      end
      expect(endpoints.keys).to match_array(api_routes)
    end

    it "builds a GET without -X, with the auth header" do
      expect(endpoints[[ "GET", "/api/v1/project" ]].curl)
        .to eq(%(curl "https://help.example.com/api/v1/project" -H "Authorization: Bearer $HELP_CENTER_API_KEY"))
    end

    it "puts a query string on the URL and fills in the ID" do
      expect(endpoints[[ "GET", "/api/v1/articles/search" ]].curl)
        .to eq(%(curl "https://help.example.com/api/v1/articles/search?q=badges&roles=exhibitor" -H "Authorization: Bearer $HELP_CENTER_API_KEY"))
    end

    it "gives other verbs with -X, and a JSON body after the headers", :aggregate_failures do
      expect(endpoints[[ "PATCH", "/api/v1/popups/:id" ]].curl).to eq(
        %(curl -X PATCH "https://help.example.com/api/v1/popups/ID" -H "Authorization: Bearer $HELP_CENTER_API_KEY" ) +
        %(-H "Content-Type: application/json" -d '{"popup":{"active":false}}')
      )
      expect(endpoints[[ "DELETE", "/api/v1/popups/:id" ]].curl)
        .to eq(%(curl -X DELETE "https://help.example.com/api/v1/popups/ID" -H "Authorization: Bearer $HELP_CENTER_API_KEY"))
    end

    it "fills in every ID of a nested path, keeping its query string" do
      expect(endpoints[[ "GET", "/api/v1/nps_surveys/:nps_survey_id/responses" ]].curl)
        .to eq(%(curl "https://help.example.com/api/v1/nps_surveys/ID/responses?group=detractor&comments=1" ) +
               %(-H "Authorization: Bearer $HELP_CENTER_API_KEY"))
    end

    it "has a summary for each" do
      expect(guide.endpoints.map(&:summary)).to all(be_present)
    end
  end

  it "never puts a secret in any snippet", :aggregate_failures do
    all_code.each do |code|
      expect(code).not_to include(project.identity_secret)
      expect(code).not_to include(project.api_key)
      expect(code).not_to include("hc_sk_")
    end
  end
end
