require "rails_helper"

RSpec.describe Projects::RotateWidgetCredentials do
  it "issues and saves a new widget key and identity secret" do
    project = create(:project)
    old_key = project.widget_key
    old_secret = project.identity_secret

    aggregate_failures do
      expect(described_class.call(project:)).to eq(project)
      project.reload
      expect(project.widget_key).to be_present
      expect(project.widget_key).not_to eq(old_key)
      expect(project.identity_secret).to match(/\A\h{64}\z/)
      expect(project.identity_secret).not_to eq(old_secret)
    end
  end
end
