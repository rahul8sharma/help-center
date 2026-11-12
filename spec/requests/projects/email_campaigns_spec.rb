require "rails_helper"

RSpec.describe "Project emails" do
  let(:project) { create(:project, name: "OneView", support_email: "help@example.com") }
  let(:exhibitor) { create(:role, project: project, name: "Exhibitor", key: "exhibitor") }
  let(:valid_params) do
    { name: "Launch", subject: %(Meet the new OneView, {{first_name | fallback: "there"}}), preheader: "It's here",
      from_name: "The OneView team", reply_to: "team@example.com", template: "plain", body: "<div>Hi {{first_name}}</div>",
      audience: "everyone" }
  end

  describe "GET index" do
    it "says when there are none, with how many contacts can get emails", :aggregate_failures do
      create(:contact, project: project)
      create(:contact, :unsubscribed, project: project)
      get project_email_campaigns_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Emails · OneView/
      assert_select "p", text: "No emails yet"
      assert_select "a[href=?]", project_contacts_path(project), text: "1 contact"
      assert_select "a[href=?]", new_project_email_campaign_path(project), text: "New email"
      assert_select "table", count: 0
    end

    it "lists each email with its status, audience and stats", :aggregate_failures do
      draft = create(:email_campaign, project: project, name: "Draft one", subject: "Soon")
      scheduled = create(:email_campaign, :scheduled, :restricted, project: project, name: "Later one")
      sent = create(:email_campaign, :sent, project: project, name: "Sent one")
      create(:email_delivery, :clicked, email_campaign: sent)
      create(:email_delivery, :sent, email_campaign: sent)
      create(:email_campaign, :sent, project: project, name: "Empty one")
      create(:email_campaign, name: "Elsewhere")

      get project_email_campaigns_path(project)

      assert_select "tbody tr", count: 4
      assert_select "tr", text: /Draft one/ do
        assert_select ".badge", text: "Draft"
        assert_select "p[title=Soon]", text: "Soon"
        assert_select "p", text: /Edited .* ago/
        assert_select "span.chip", text: "Everyone"
        assert_select "a[aria-label='Edit Draft one'][href=?]", edit_project_email_campaign_path(project, draft)
        assert_select "form[action=?][data-turbo-confirm='Delete Draft one?']", project_email_campaign_path(project, draft)
      end
      assert_select "tr", text: /Later one/ do
        assert_select ".badge", text: "Scheduled"
        assert_select "p", text: /Goes out .* UTC/
        assert_select "li.chip", text: scheduled.roles.sole.name
      end
      assert_select "tr", text: /Sent one/ do
        assert_select ".badge", text: "Sent"
        assert_select "p", text: /Sent \w+ \d+, \d{4}/
        assert_select "td", text: "2"
        assert_select "span", text: "50%", count: 2
        assert_select "a[aria-label='Report of Sent one'][href=?]", project_email_campaign_path(project, sent)
        assert_select "form[data-turbo-confirm='Delete Sent one and its stats?']"
      end
      assert_select "tr", text: /Empty one/ do
        assert_select "td", text: "0"
        assert_select "span", text: "—", count: 2
      end
    end

    it "pages", :aggregate_failures do
      create_list(:email_campaign, Pagination::PER_PAGE + 1, project: project)
      get project_email_campaigns_path(project, page: 2)

      assert_select "tbody tr", count: 1
      assert_select "nav[aria-label=Pagination] a[href=?]", project_email_campaigns_path(project)
    end
  end

  describe "GET show" do
    it "shows a draft ready to send, test and schedule, with its preview", :aggregate_failures do
      campaign = create(:email_campaign, project: project, name: "Launch", subject: "Hi {{first_name}}")
      create(:contact, project: project)
      get project_email_campaign_path(project, campaign)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Launch · OneView/
      assert_select "h3", text: "Ready to send?"
      assert_select "p", text: /It goes to 1 contact with an email address who haven't unsubscribed\./
      assert_select "form[action=?] button:not([disabled])", project_email_campaign_delivery_path(project, campaign), text: "Send now"
      assert_select "form[action=?] input[name=to][value=?]", project_email_campaign_test_email_path(project, campaign), Actor.staff.email
      assert_select "form[action=?] input[name=scheduled_at]", project_email_campaign_schedule_path(project, campaign)
      assert_select "input[type=submit][value=Schedule]"
      assert_select "button", text: "Unschedule", count: 0
      assert_select "a[href=?]", edit_project_email_campaign_path(project, campaign), text: "Edit"
      assert_select "nav[aria-label=Email] a[aria-current=page]", text: "Overview"
      assert_select "#email_preview p", text: "Hi Alex"
      assert_select "#email_preview iframe[srcdoc][sandbox]"
    end

    it "can't be sent now while nobody can get it", :aggregate_failures do
      campaign = create(:email_campaign, :restricted, project: project)
      get project_email_campaign_path(project, campaign)

      assert_select "button[disabled]", text: "Send now"
      assert_select "p", text: /with one of its roles\.\s+Contacts appear when your site identifies/
    end

    it "shows a scheduled email's time, with Unschedule", :aggregate_failures do
      campaign = create(:email_campaign, :scheduled, project: project, scheduled_at: Time.utc(2030, 1, 2, 9, 30))
      get project_email_campaign_path(project, campaign)

      assert_select "h3", text: "Scheduled for January 02, 2030 09:30 UTC"
      assert_select "form[action=?] button", project_email_campaign_schedule_path(project, campaign), text: "Unschedule"
      assert_select "input[name=scheduled_at][value='2030-01-02T09:30']"
      assert_select "input[type=submit][value=Reschedule]"
    end

    it "previews it as the chosen contact" do
      campaign = create(:email_campaign, project: project, subject: "Hi {{first_name}}")
      contact = create(:contact, project: project, name: "Ada Lovelace")
      get project_email_campaign_path(project, campaign, contact_id: contact.id)

      assert_select "#email_preview p", text: "Hi Ada"
    end

    it "shows a sent email's stats instead", :aggregate_failures do
      campaign = create(:email_campaign, :sent, project: project)
      create(:email_delivery, :clicked, email_campaign: campaign)
      create(:email_delivery, :failed, email_campaign: campaign)
      create(:email_delivery, email_campaign: campaign)
      get project_email_campaign_path(project, campaign)

      assert_select "h3", text: "Ready to send?", count: 0
      assert_select "a", text: "Edit", count: 0
      assert_select "section", text: /Sent\s+1\s+1 still sending/
      assert_select "section", text: /Unsubscribed\s+0%/
      assert_select "a[href=?]", project_email_campaign_recipients_path(project, campaign, filter: "failed"), text: "See why"
      assert_select "form[data-turbo-confirm='Delete this email and its stats? It has already been sent.']"
    end

    it "shows a fully sent email's recipients and no failures", :aggregate_failures do
      campaign = create(:email_campaign, :sent, project: project)
      create(:email_delivery, :opened, email_campaign: campaign)
      get project_email_campaign_path(project, campaign)

      assert_select "section", text: /Sent\s+1\s+of 1 recipient/
      assert_select "section", text: /Opened\s+100%\s+1 person/
      assert_select "section", text: /Failed\s+0\s+None/
    end

    it "is a 404 for another project's email" do
      get project_email_campaign_path(project, create(:email_campaign))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET new" do
    it "renders the form beside a live preview", :aggregate_failures do
      exhibitor
      get new_project_email_campaign_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "input[name='email_campaign[name]'][required][maxlength='80']"
      assert_select "input[name='email_campaign[subject]'][required][maxlength='150']"
      assert_select "input[name='email_campaign[from_name]'][placeholder=OneView]"
      assert_select "input[name='email_campaign[reply_to]'][placeholder='help@example.com']"
      assert_select "input[name='email_campaign[template]'][value=branded][checked]"
      assert_select "input[name='email_campaign[role_ids][]'][value=?]", exhibitor.id.to_s
      assert_select "button[data-variable-picker-tag-param=?]", %({{first_name | fallback: "there"}}), text: "First name"
      assert_select "[data-email-preview-url-value=?]", project_email_preview_path(project)
      assert_select "input[type=submit][value='Save draft']"
      assert_select "a[href=?]", project_email_campaigns_path(project), text: "Cancel"
      assert_select "#email_preview p", text: "Your subject"
    end

    it "says when the project has no support email" do
      project.update!(support_email: nil)
      get new_project_email_campaign_path(project)

      assert_select "p.hint", text: /\(none set\)/
    end
  end

  describe "POST create" do
    it "saves a draft", :aggregate_failures do
      expect { post project_email_campaigns_path(project), params: { email_campaign: valid_params } }
        .to change(project.email_campaigns, :count).by(1)

      campaign = project.email_campaigns.sole
      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(flash[:notice]).to eq("Email saved as a draft. Send a test, then send or schedule it.")
      expect(campaign).to have_attributes(name: "Launch", status: "draft", template: "plain", from_name: "The OneView team",
                                          reply_to: "team@example.com")
      expect(campaign.body.to_plain_text).to eq("Hi {{first_name}}")
    end

    it "saves the roles of a restricted email" do
      post project_email_campaigns_path(project),
           params: { email_campaign: valid_params.merge(audience: "restricted", role_ids: [ "", exhibitor.id ]) }

      expect(project.email_campaigns.sole.roles).to eq([ exhibitor ])
    end

    it "shows the errors", :aggregate_failures do
      expect { post project_email_campaigns_path(project), params: { email_campaign: valid_params.merge(name: "", subject: "Hi {{frist}}") } }
        .not_to change(EmailCampaign, :count)

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "[role=alert] li", text: "Name can't be blank"
      assert_select "[role=alert] li", text: "Subject uses {{frist}}, which isn't a variable"
    end
  end

  describe "GET edit" do
    it "renders the form for a draft", :aggregate_failures do
      campaign = create(:email_campaign, project: project, name: "Launch")
      get edit_project_email_campaign_path(project, campaign)

      expect(response).to have_http_status(:ok)
      assert_select "input[name='email_campaign[name]'][value=Launch]"
      assert_select "input[type=submit][value='Save email']"
      assert_select "a[href=?]", project_email_campaign_path(project, campaign), text: "Cancel"
    end

    it "sends a sent email back to its page", :aggregate_failures do
      campaign = create(:email_campaign, :sent, project: project)
      get edit_project_email_campaign_path(project, campaign)

      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(flash[:alert]).to eq("This email has been sent, so it can't be changed.")
    end
  end

  describe "PATCH update" do
    let(:campaign) { create(:email_campaign, :scheduled, project: project, name: "Launch") }

    it "saves the changes", :aggregate_failures do
      patch project_email_campaign_path(project, campaign), params: { email_campaign: { name: "Launch v2" } }

      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(flash[:notice]).to eq("Email updated.")
      expect(campaign.reload).to have_attributes(name: "Launch v2", status: "scheduled")
    end

    it "shows the errors", :aggregate_failures do
      patch project_email_campaign_path(project, campaign), params: { email_campaign: { body: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      assert_select "[role=alert] li", text: "Body can't be blank"
    end

    it "won't change a sent email", :aggregate_failures do
      campaign.update_columns(status: "sent", scheduled_at: nil, sent_at: Time.current)
      patch project_email_campaign_path(project, campaign), params: { email_campaign: { name: "Changed" } }

      expect(response).to redirect_to(project_email_campaign_path(project, campaign))
      expect(campaign.reload.name).to eq("Launch")
    end

    it "is a 400 without email fields" do
      patch project_email_campaign_path(project, campaign), params: {}

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe "DELETE destroy" do
    it "deletes the email with its stats", :aggregate_failures do
      campaign = create(:email_campaign, :sent, project: project)
      create(:email_delivery, email_campaign: campaign)
      delete project_email_campaign_path(project, campaign)

      expect(response).to redirect_to(project_email_campaigns_path(project))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Email deleted, with its stats.")
      expect([ EmailCampaign.count, EmailDelivery.count, Contact.count ]).to eq([ 0, 0, 1 ])
    end
  end

  it "shows staff the alert of a refused action", :aggregate_failures do
    campaign = create(:email_campaign, :sent, project: project)
    get edit_project_email_campaign_path(project, campaign)
    follow_redirect!

    expect(response.body).to include("This email has been sent, so it can&#39;t be changed.")
  end
end
