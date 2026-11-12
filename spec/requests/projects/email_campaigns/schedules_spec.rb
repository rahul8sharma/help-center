require "rails_helper"

RSpec.describe "Scheduling an email" do
  let(:project) { create(:project, name: "OneView") }
  let(:campaign) { create(:email_campaign, project: project) }
  let(:now) { Time.utc(2026, 11, 12, 12, 0) }

  around { |example| travel_to(now) { example.run } }

  describe "POST create" do
    def schedule(at) = post(project_email_campaign_schedule_path(project, campaign), params: { scheduled_at: at })

    it "schedules it for the time, in UTC", :aggregate_failures do
      schedule("2026-11-20T09:30")

      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(flash[:notice]).to eq("Scheduled for November 20, 2026 09:30 UTC.")
      expect(campaign.reload).to have_attributes(status: "scheduled", scheduled_at: Time.utc(2026, 11, 20, 9, 30))
      expect(DeliverEmailCampaignJob).to have_been_enqueued.with(campaign).at(Time.utc(2026, 11, 20, 9, 30))
    end

    it "moves a scheduled email" do
      campaign.update!(status: :scheduled, scheduled_at: now + 1.day)
      schedule("2026-11-25T08:00")

      expect(campaign.reload.scheduled_at).to eq(Time.utc(2026, 11, 25, 8))
    end

    it "refuses a time in the past", :aggregate_failures do
      schedule("2026-11-12T11:59")

      expect(flash[:alert]).to eq("Couldn't schedule it: Scheduled at must be in the future.")
      expect(campaign.reload).to be_draft
      expect(DeliverEmailCampaignJob).not_to have_been_enqueued
    end

    [ nil, "", "2026-13-45T25:00", "soon" ].each do |at|
      it "refuses #{at.inspect} as no time", :aggregate_failures do
        schedule(at)

        expect(flash[:alert]).to eq("Couldn't schedule it: Scheduled at can't be blank.")
        expect(campaign.reload).to be_draft
      end
    end

    it "won't schedule an email already sent" do
      campaign.update_columns(status: "sent", sent_at: now)
      schedule("2026-11-20T09:30")

      expect(flash[:alert]).to eq("This email has already been sent.")
    end

    it "sends an invalid email back to the form", :aggregate_failures do
      campaign.update_columns(preheader: "{{a}} {{b}}")
      schedule("2026-11-20T09:30")

      expect(response).to redirect_to(edit_project_email_campaign_path(project, campaign))
      expect(flash[:alert]).to eq("Fix this before scheduling: Preheader uses {{a}} and {{b}}, which aren't variables.")
    end
  end

  describe "DELETE destroy" do
    def unschedule = delete(project_email_campaign_schedule_path(project, campaign))

    it "makes a scheduled email a draft again", :aggregate_failures do
      campaign.update!(status: :scheduled, scheduled_at: now + 1.day)
      unschedule

      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(flash[:notice]).to eq("Unscheduled. It's a draft again.")
      expect(campaign.reload).to have_attributes(status: "draft", scheduled_at: nil)
    end

    it "unschedules a restricted email whose only role was deleted" do
      campaign = create(:email_campaign, :restricted, :scheduled, project: project)
      campaign.roles.sole.destroy!
      delete project_email_campaign_schedule_path(project, campaign)

      expect(campaign.reload).to have_attributes(status: "draft", scheduled_at: nil)
    end

    it "says when it isn't scheduled" do
      unschedule

      expect(flash[:alert]).to eq("This email isn't scheduled.")
    end
  end
end
