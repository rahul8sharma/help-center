require "rails_helper"

RSpec.describe Actor do
  it "credits the staff area to the placeholder staff member", :aggregate_failures do
    expect(described_class.staff).to have_attributes(name: "Rahul Sharma", email: "rahul.sharma@saksoft.com", source: "staff")
    expect(described_class.staff).to eq(described_class.staff)
  end

  it "credits the REST API, which has no email" do
    expect(described_class.api).to have_attributes(name: "REST API", email: nil, source: "api")
  end

  it "has a source the audit log accepts", :aggregate_failures do
    expect(AuditEvent.sources.keys).to include(described_class.staff.source, described_class.api.source)
  end
end
