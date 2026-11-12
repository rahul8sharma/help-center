require "rails_helper"

RSpec.describe "Project contacts" do
  let(:project) { create(:project, name: "OneView") }

  def names = css_select("tbody tr td:first-child a").map { |link| link.text.squish }

  describe "GET index" do
    it "explains where contacts come from when there are none", :aggregate_failures do
      get project_contacts_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Contacts · OneView/
      assert_select "details[open] summary", text: "Where contacts come from"
      assert_select "p", text: "No contacts yet"
      assert_select "table", count: 0
    end

    it "lists the contacts, most recently seen first, with their roles and whether they get emails", :aggregate_failures do
      create(:role, project: project, name: "Exhibitor", key: "exhibitor")
      create(:contact, project: project, name: "Ada", email: "ada@example.com", external_id: "u-1", role_keys: %w[exhibitor vip],
                       last_seen_at: 1.hour.ago)
      create(:contact, :without_email, project: project, name: nil, external_id: "u-2", last_seen_at: nil)
      create(:contact, :unsubscribed, project: project, name: nil, email: "cy@example.com", last_seen_at: 2.hours.ago)
      create(:contact, name: "Elsewhere")

      get project_contacts_path(project)

      expect(names).to eq([ "Ada", "cy@example.com", "Unnamed" ])
      assert_select "details[open]", count: 0
      assert_select "tr", text: /Ada/ do
        assert_select "p", text: "ada@example.com"
        assert_select "code", text: "u-1"
        assert_select "li.chip[title=exhibitor]", text: "Exhibitor"
        assert_select "li.chip[title=vip]", text: "vip"
        assert_select ".badge", text: "Subscribed"
        assert_select "time", text: /ago/
      end
      assert_select "tr", text: /cy@example.com/ do
        assert_select ".badge", text: "Unsubscribed"
        assert_select "p", count: 0
      end
      assert_select "tr", text: /Unnamed/ do
        assert_select ".badge", text: "No email"
        assert_select "span", text: "—"
        assert_select "span", text: "Never on your site"
      end
      assert_select "select[name=role] option[value=exhibitor]", text: "Exhibitor"
    end

    it "searches and filters by role and email", :aggregate_failures do
      create(:contact, project: project, name: "Ada Lovelace", role_keys: %w[exhibitor], last_seen_at: 1.minute.ago)
      create(:contact, :unsubscribed, project: project, name: "Bo Lovelace", role_keys: %w[buyer], last_seen_at: 2.minutes.ago)
      create(:contact, :without_email, project: project, name: "Cy", role_keys: %w[exhibitor], last_seen_at: 3.minutes.ago)

      { { q: "lovelace" } => [ "Ada Lovelace", "Bo Lovelace" ],
        { role: "exhibitor" } => [ "Ada Lovelace", "Cy" ],
        { email: "subscribed" } => [ "Ada Lovelace" ],
        { email: "unsubscribed" } => [ "Bo Lovelace" ],
        { email: "no_email" } => [ "Cy" ],
        { email: "anything" } => [ "Ada Lovelace", "Bo Lovelace", "Cy" ],
        { q: "lovelace", role: "buyer", email: "unsubscribed" } => [ "Bo Lovelace" ] }.each do |filters, expected|
        get project_contacts_path(project, filters)
        expect(names).to eq(expected), filters.inspect
      end
      assert_select "a[href=?]", project_contacts_path(project), text: "Clear"

      get project_contacts_path(project, q: "nobody")
      assert_select "p", text: "No contacts match"
      assert_select "p", text: "Try other filters."
    end

    it "pages, keeping the filters", :aggregate_failures do
      create_list(:contact, Projects::ContactsController::PER_PAGE + 1, project: project)
      get project_contacts_path(project, q: "contact", page: 2)

      assert_select "tbody tr", count: 1
      assert_select "nav[aria-label=Pagination] a[href=?]", project_contacts_path(project, q: "contact")
    end
  end

  describe "GET show" do
    it "shows the contact's profile and the emails sent to them", :aggregate_failures do
      create(:role, project: project, name: "Exhibitor", key: "exhibitor")
      contact = create(:contact, project: project, name: "Ada", email: "ada@example.com", external_id: "u-1", role_keys: %w[exhibitor],
                                 first_seen_at: 1.day.ago)
      launch = create(:email_campaign, :sent, project: project, name: "Launch")
      create(:email_delivery, :clicked, :unsubscribed, email_campaign: launch, contact: contact)
      create(:email_delivery, :failed, email_campaign: create(:email_campaign, :sent, project: project, name: "Bounced"), contact: contact)
      create(:email_delivery, email_campaign: create(:email_campaign, :sending, project: project, name: "Going"), contact: contact)

      get project_contact_path(project, contact)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Ada · OneView/
      assert_select "h2", text: /Ada\s+Subscribed/
      assert_select "form[action=?] button", project_contact_subscription_path(project, contact), text: "Unsubscribe"
      assert_select "dd code", text: "u-1"
      assert_select "li.chip", text: "Exhibitor"
      assert_select "li", text: /Launch\s+Sent .* ago\s+· Opened · Clicked · Unsubscribed/
      assert_select "li", text: /Bounced\s+Failed/
      assert_select "li", text: /Going\s+Sending/
      assert_select "a[href=?]", project_email_campaign_path(project, launch), text: "Launch"
    end

    it "offers to subscribe an unsubscribed contact again", :aggregate_failures do
      contact = create(:contact, :unsubscribed, project: project, name: nil, email: "ada@example.com", first_seen_at: nil, last_seen_at: nil)
      get project_contact_path(project, contact)

      assert_select "button", text: "Subscribe again"
      assert_select "dt", text: "Unsubscribed"
      assert_select "dd span", text: "Not given"
      assert_select "dd span", text: "Never on your site"
      assert_select "p", text: "No emails sent to them yet."
    end

    it "offers no subscription change for a contact without an email", :aggregate_failures do
      contact = create(:contact, :without_email, project: project, name: nil, external_id: "42")
      get project_contact_path(project, contact)

      assert_select "h2", text: /User 42\s+No email/
      assert_select "button", text: /Unsubscribe|Subscribe again/, count: 0
    end

    it "is a 404 for another project's contact" do
      get project_contact_path(project, create(:contact))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE destroy" do
    it "deletes the contact, keeping the stats of emails sent to them", :aggregate_failures do
      contact = create(:contact, project: project, name: "Ada")
      delivery = create(:email_delivery, :sent, contact: contact, email_campaign: create(:email_campaign, :sent, project: project))
      delete project_contact_path(project, contact)

      expect(response).to redirect_to(project_contacts_path(project))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Ada deleted. They're added again if your site identifies them.")
      expect(Contact.count).to eq(0)
      expect(delivery.reload.contact_id).to be_nil
    end
  end
end
