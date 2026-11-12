require "rails_helper"

RSpec.describe ProjectSerializer do
  it "shows the project's public details" do
    project = create(:project, name: "One View", description: "Exhibitors", widget_tabs: %w[home support], require_verified_identity: true)

    expect(described_class.call(project)).to eq(
      id: "one-view", name: "One View", description: "Exhibitors", enabled: true, brand_color: "#0f766e",
      support_email: "support@example.com", widget_key: project.widget_key, widget_tabs: %w[home support],
      allowed_origins: [ "https://portal.example.com" ], require_verified_identity: true, created_at: project.created_at
    )
  end

  it "never shows a secret", :aggregate_failures do
    project = create(:project, enabled: false, api_key_last_used_at: 1.minute.ago)
    json = described_class.call(project).to_json

    expect(described_class.call(project)).to include(enabled: false, require_verified_identity: false)
    expect(json).not_to include(project.identity_secret)
    expect(json).not_to include(project.api_key)
    expect(described_class.call(project).keys).not_to include(:identity_secret, :api_key, :api_key_last_used_at)
  end
end
