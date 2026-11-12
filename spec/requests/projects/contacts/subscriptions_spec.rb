require "rails_helper"

RSpec.describe "A contact's email subscription" do
  let(:project) { create(:project, name: "OneView") }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }

  describe "DELETE (unsubscribe)" do
    it "unsubscribes them", :aggregate_failures do
      contact = create(:contact, project: project, name: "Ada")
      travel_to(now) { delete project_contact_subscription_path(project, contact) }

      expect(response).to redirect_to(project_contact_path(project, contact))
      expect(flash[:notice]).to eq("Ada won't get any more emails.")
      expect(contact.reload.unsubscribed_at).to eq(now)
    end

    it "keeps when they first unsubscribed" do
      contact = create(:contact, project: project, unsubscribed_at: now - 1.day)
      delete project_contact_subscription_path(project, contact)

      expect(contact.reload.unsubscribed_at).to eq(now - 1.day)
    end
  end

  describe "POST (subscribe again)" do
    it "subscribes them again", :aggregate_failures do
      contact = create(:contact, :unsubscribed, project: project, name: "Ada")
      post project_contact_subscription_path(project, contact)

      expect(response).to redirect_to(project_contact_path(project, contact))
      expect(flash[:notice]).to eq("Ada will get emails again.")
      expect(contact.reload).to be_subscribed
    end
  end

  it "is a 404 for another project's contact" do
    post project_contact_subscription_path(project, create(:contact))

    expect(response).to have_http_status(:not_found)
  end
end
