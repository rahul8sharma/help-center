module ApiHelpers
  # The Authorization header the REST API expects for `project`.
  def api_headers(project = self.project, key: project.api_key)
    { "Authorization" => "Bearer #{key}" }
  end

  def json = response.parsed_body

  def json_error = response.parsed_body.fetch("error")
end

# A project whose REST API is called with its own key: send `headers`.
RSpec.shared_context "an API project" do
  let(:project) { create(:project, name: "OneView") }
  let(:headers) { api_headers(project) }
end

# What every REST API endpoint does about the key. The including group defines
# `call_api(headers)`, which makes its request with those headers.
RSpec.shared_examples "an authenticated API endpoint" do
  it "is a 401, in JSON, without an API key", :aggregate_failures do
    call_api({})

    expect(response).to have_http_status(:unauthorized)
    expect(response.media_type).to eq("application/json")
    expect(json_error).to eq("status" => 401, "message" => "Missing or invalid API key. Send it as: Authorization: Bearer <API key>.")
  end

  it "is a 401 with a wrong key, a revoked key or the widget key", :aggregate_failures do
    [ "hc_sk_#{"x" * 40}", project.widget_key, project.identity_secret ].each do |key|
      call_api(api_headers(key: key))
      expect(response).to have_http_status(:unauthorized)
    end

    old_key = project.api_key
    project.regenerate_credential!("api_key")
    call_api(api_headers(key: old_key))
    expect(response).to have_http_status(:unauthorized)
  end

  it "is a 401 with a key that isn't sent as a Bearer token" do
    call_api({ "Authorization" => "Basic #{Base64.strict_encode64("#{project.api_key}:")}" })

    expect(response).to have_http_status(:unauthorized)
  end

  it "doesn't note a rejected call as a use of the key" do
    call_api(api_headers(key: "hc_sk_wrong"))

    expect(project.reload.api_key_last_used_at).to be_nil
  end

  it "notes when the key was used, and sets no cookies", :aggregate_failures do
    freeze_time do
      call_api(api_headers)

      expect(response).to be_successful
      expect(project.reload.api_key_last_used_at).to eq(Time.current)
      expect(response.headers["Set-Cookie"]).to be_blank
    end
  end

  it "keeps working for a disabled project" do
    project.update!(enabled: false)
    call_api(api_headers)

    expect(response).to be_successful
  end
end

RSpec.configure do |config|
  config.include ApiHelpers, type: :request
end
