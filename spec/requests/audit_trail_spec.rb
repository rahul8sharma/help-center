require "rails_helper"

# End to end: changes made through the staff area and the REST API reach the project's
# audit log (AuditEvent), credited to the right actor; the widget writes nothing.
RSpec.describe "Audit trail" do
  let!(:project) { create(:project, name: "OneView") }
  let!(:exhibitor) { create(:role, project: project, name: "Exhibitor", key: "exhibitor") }
  let!(:buyer) { create(:role, project: project, name: "Buyer", key: "buyer") }
  let(:hidden) { [ AuditEvent::REDACTED, AuditEvent::REDACTED ] }
  let(:staff) { { actor_name: "Rahul Sharma", actor_email: "rahul.sharma@saksoft.com", source: "staff" } }

  def event = AuditEvent.sole

  describe "the staff area" do
    it "logs a new project in its own log" do
      post projects_path, params: { project: { name: "Expo", brand_color: "#2563eb", widget_tabs: [ "", "home" ] } }

      expect(event).to have_attributes(project: Project.find_by!(slug: "expo"), auditable_type: "Project", auditable_label: "Expo",
                                       action: "created", **staff)
    end

    it "logs an edit of the project's details", :aggregate_failures do
      patch project_path(project), params: { project: { name: "OneView Live", allowed_origins_text: "https://a.example.com\nhttps://b.example.com" } }

      expect(event).to have_attributes(auditable_type: "Project", auditable_label: "OneView Live", action: "updated", **staff)
      expect(event.changeset).to eq("name" => [ "OneView", "OneView Live" ],
                                    "allowed_origins" => [ [ "https://portal.example.com" ], %w[https://a.example.com https://b.example.com] ])
    end

    it "logs an article's new status and roles in one event", :aggregate_failures do
      article = create(:article, project: project, title: "Badges")
      freeze_time do
        patch project_article_path(project, article),
              params: { article: { status: "published", audience: "restricted", role_ids: [ "", buyer.id, exhibitor.id ] } }

        expect(event).to have_attributes(auditable_type: "Article", auditable_id: article.id, auditable_label: "Badges", action: "updated", **staff)
        expect(event.changeset).to eq("status" => %w[draft published], "audience" => %w[everyone restricted],
                                      "published_at" => [ nil, Time.current.utc.iso8601 ], "roles" => [ [], %w[buyer exhibitor] ])
      end
    end

    it "logs a change of an article's roles alone" do
      article = create(:article, project: project, audience: :restricted, roles: [ exhibitor ])
      patch project_article_path(project, article), params: { article: { role_ids: [ "", buyer.id ] } }

      expect(event.changeset).to eq("roles" => [ %w[exhibitor], %w[buyer] ])
    end

    it "logs a change of an article's body as text" do
      article = create(:article, project: project, body: "<p>Old words.</p>")
      patch project_article_path(project, article), params: { article: { body: "<p>New <em>words</em>.</p>" } }

      expect(event.changeset).to eq("body" => [ "Old words.", "New words." ])
    end

    it "logs nothing when an article is saved unchanged, or a change is rejected", :aggregate_failures do
      article = create(:article, project: project, title: "Badges", body: "<p>Same.</p>")
      patch project_article_path(project, article), params: { article: { title: "Badges", body: "<p>Same.</p>", role_ids: [ "" ] } }
      patch project_article_path(project, article), params: { article: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(AuditEvent.count).to eq(0)
    end

    it "logs creating and deleting an article", :aggregate_failures do
      post project_articles_path(project), params: { article: { title: "How to pay", body: "<p>By card.</p>" } }
      delete project_article_path(project, "how-to-pay")

      created, deleted = AuditEvent.order(:id)
      expect(created).to have_attributes(action: "created", auditable_label: "How to pay")
      expect(created.changeset).to include("title" => [ nil, "How to pay" ], "body" => [ nil, "By card." ])
      expect(deleted).to have_attributes(action: "deleted", auditable_label: "How to pay", changeset: {})
    end

    it "logs publishing and unpublishing an article", :aggregate_failures do
      article = create(:article, project: project)
      post project_article_publication_path(project, article)
      delete project_article_publication_path(project, article)

      expect(AuditEvent.order(:id).map { |e| e.changeset["status"] }).to eq([ %w[draft published], %w[published draft] ])
    end

    it "logs collections and roles", :aggregate_failures do
      post project_collections_path(project), params: { collection: { name: "Billing" } }
      patch project_role_path(project, buyer), params: { role: { name: "Buyers" } }
      delete project_role_path(project, exhibitor)

      expect(AuditEvent.order(:id).map { |e| [ e.auditable_type, e.action, e.auditable_label ] })
        .to eq([ [ "Collection", "created", "Billing" ], [ "Role", "updated", "Buyers" ], [ "Role", "deleted", "Exhibitor" ] ])
    end

    it "logs a popup switched on" do
      popup = create(:popup, project: project)
      post project_popup_activation_path(project, popup)

      expect(event).to have_attributes(auditable_type: "Popup", summary: "Updated popup", changeset: { "active" => [ false, true ] })
    end

    it "logs an NPS survey's life: created, edited with its roles, switched off and deleted", :aggregate_failures do
      post project_nps_surveys_path(project), params: { nps_survey: { name: "Q4 NPS", question: "Recommend us?", frequency: "once" } }
      survey = project.nps_surveys.sole
      patch project_nps_survey_path(project, survey),
            params: { nps_survey: { question: "Would you recommend us?", audience: "restricted", role_ids: [ "", exhibitor.id ] } }
      post project_nps_survey_activation_path(project, survey)
      delete project_nps_survey_path(project, survey)

      created, updated, activated, deleted = AuditEvent.order(:id)
      expect(created).to have_attributes(auditable_type: "NpsSurvey", auditable_id: survey.id, auditable_label: "Q4 NPS", action: "created",
                                         **staff)
      expect(updated.changeset).to eq("question" => [ "Recommend us?", "Would you recommend us?" ],
                                      "audience" => %w[everyone restricted], "roles" => [ [], %w[exhibitor] ])
      expect(activated.changeset).to eq("active" => [ false, true ])
      expect(deleted).to have_attributes(action: "deleted", auditable_label: "Q4 NPS")
      expect(AuditEvent.order(:id).map(&:type_name).uniq).to eq([ "NPS survey" ])
    end

    it "logs the surveys copied into a copy of the project" do
      create(:nps_survey, project: project, audience: :restricted, roles: [ exhibitor ])
      post project_copy_path(project), params: { project: { name: "OneView EU", widget_tabs: [ "", "home" ] } }

      copy = Project.find_by!(slug: "oneview-eu")
      expect(copy.audit_events.find_by!(auditable_type: "NpsSurvey").changeset["roles"]).to eq([ [], %w[exhibitor] ])
    end

    it "logs an email's life: created, edited, scheduled, unscheduled, sent and deleted", :aggregate_failures do
      create(:contact, project: project)
      post project_email_campaigns_path(project),
           params: { email_campaign: { name: "Launch", subject: "Hi", body: "<div>Hello</div>", template: "branded", audience: "everyone" } }
      campaign = project.email_campaigns.sole
      patch project_email_campaign_path(project, campaign),
            params: { email_campaign: { subject: "Hi {{first_name}}", audience: "restricted", role_ids: [ "", exhibitor.id ] } }
      post project_email_campaign_schedule_path(project, campaign), params: { scheduled_at: 1.day.from_now.iso8601 }
      delete project_email_campaign_schedule_path(project, campaign)
      patch project_email_campaign_path(project, campaign), params: { email_campaign: { audience: "everyone" } }
      post project_email_campaign_delivery_path(project, campaign)
      delete project_email_campaign_path(project, campaign)

      events = AuditEvent.order(:id)
      expect(events.map(&:summary)).to eq([ "Created email", "Updated email", "Scheduled email", "Unscheduled email", "Updated email",
                                            "Sent email", "Deleted email" ])
      expect(events).to all(have_attributes(auditable_type: "EmailCampaign", auditable_id: campaign.id, auditable_label: "Launch", **staff))
      expect(events.first.changeset).to include("name" => [ nil, "Launch" ], "subject" => [ nil, "Hi" ], "body" => [ nil, "Hello" ])
      expect(events.second.changeset).to eq("subject" => [ "Hi", "Hi {{first_name}}" ], "audience" => %w[everyone restricted],
                                            "roles" => [ [], %w[exhibitor] ])
      expect(events[5].changeset).to eq("status" => %w[draft sending])
    end

    it "logs nothing when an email is sent out by its job", :aggregate_failures do
      create(:contact, project: project)
      campaign = travel_to(1.day.ago) { create(:email_campaign, :scheduled, project: project, scheduled_at: 1.hour.from_now) }
      get project_path(project)
      DeliverEmailCampaignJob.perform_now(campaign)

      expect(campaign.reload).to be_sent
      expect(AuditEvent.count).to eq(0)
    end

    it "logs a contact unsubscribed, resubscribed and deleted by staff", :aggregate_failures do
      contact = create(:contact, project: project, name: "Ada")
      delete project_contact_subscription_path(project, contact)
      post project_contact_subscription_path(project, contact)
      delete project_contact_path(project, contact)

      expect(AuditEvent.order(:id).map { |e| [ e.auditable_type, e.auditable_label, e.summary, e.source ] })
        .to eq([ [ "Contact", "Ada", "Unsubscribed contact from emails", "staff" ], [ "Contact", "Ada", "Resubscribed contact to emails", "staff" ],
                 [ "Contact", "Ada", "Deleted contact", "staff" ] ])
    end

    it "logs the emails copied into a copy of the project, as drafts" do
      create(:email_campaign, :sent, project: project, name: "Launch", audience: :restricted, roles: [ exhibitor ])
      post project_copy_path(project), params: { project: { name: "OneView EU", widget_tabs: [ "", "home" ] } }

      copy = Project.find_by!(slug: "oneview-eu")
      expect(copy.audit_events.find_by!(auditable_type: "EmailCampaign").changeset)
        .to include("name" => [ nil, "Launch" ], "roles" => [ [], %w[exhibitor] ])
    end

    Project::CREDENTIALS.each do |credential|
      it "logs that the #{credential.humanize(capitalize: false)} was regenerated, without its value", :aggregate_failures do
        patch project_credential_path(project, credential)

        expect(event).to have_attributes(auditable_type: "Project", changeset: { credential => hidden }, **staff)
        expect(event.summary).to eq("Regenerated the #{AuditEvent::KEY_NAMES.fetch(credential)}")
        expect(event.changeset.to_s).not_to include(project.reload.public_send(credential))
      end
    end

    it "logs disabling and enabling the project", :aggregate_failures do
      delete project_enablement_path(project)
      post project_enablement_path(project)
      post project_enablement_path(project)

      expect(AuditEvent.order(:id).map(&:summary)).to eq([ "Disabled the project", "Enabled the project" ])
    end

    it "logs the security settings" do
      patch project_settings_path(project), params: { project: { require_verified_identity: "1" } }

      expect(event.changes_list).to eq([ [ "Require verified identity", "Off", "On" ] ])
    end

    it "logs a copy and everything copied into it in the copy's log", :aggregate_failures do
      create(:article, project: project, audience: :restricted, roles: [ exhibitor ])
      post project_copy_path(project), params: { project: { name: "OneView EU", widget_tabs: [ "", "home" ] } }

      copy = Project.find_by!(slug: "oneview-eu")
      expect(AuditEvent.where.not(project: copy)).to be_empty
      expect(copy.audit_events.group(:auditable_type).count).to eq("Project" => 1, "Role" => 2, "Article" => 1)
      expect(copy.audit_events.find_by!(auditable_type: "Article").changeset["roles"]).to eq([ [], %w[exhibitor] ])
    end

    it "shows the changes on the Activity page" do
      article = create(:article, project: project, title: "Badges")
      patch project_article_path(project, article), params: { article: { title: "Badge pickup" } }
      get project_audit_log_path(project)

      expect(response.body).to include("updated article", "Badge pickup")
    end
  end

  describe "the REST API" do
    let(:headers) { api_headers(project) }

    it "logs a popup it creates, credited to the REST API", :aggregate_failures do
      post api_v1_popups_path, headers:, as: :json,
                               params: { popup: { title: "Hall B", body: "<p>Now open.</p>", audience: "restricted", roles: "exhibitor,buyer",
                                                  starts_at: "2026-12-01T09:00:00+05:30" } }

      expect(response).to have_http_status(:created)
      expect(event).to have_attributes(project: project, auditable_type: "Popup", auditable_id: response.parsed_body.dig("data", "id"),
                                       auditable_label: "Hall B", action: "created", actor_name: "REST API", actor_email: nil, source: "api")
      expect(event.changeset).to include("title" => [ nil, "Hall B" ], "body" => [ nil, "Now open." ],
                                         "starts_at" => [ nil, "2026-12-01T03:30:00Z" ], "roles" => [ [], %w[buyer exhibitor] ])
    end

    it "logs updating and deleting a popup", :aggregate_failures do
      popup = create(:popup, project: project, title: "Hall B", audience: :restricted, roles: [ exhibitor ])
      patch api_v1_popup_path(popup), headers:, as: :json, params: { popup: { active: true, roles: [ "buyer" ] } }
      delete api_v1_popup_path(popup), headers: headers

      updated, deleted = AuditEvent.order(:id)
      expect(updated.changeset).to eq("active" => [ false, true ], "roles" => [ %w[exhibitor], %w[buyer] ])
      expect(deleted).to have_attributes(action: "deleted", source: "api")
    end

    it "logs the contacts it creates, changes and deletes, credited to the REST API", :aggregate_failures do
      post api_v1_contacts_path, headers:, as: :json, params: { contact: { user_id: "42", name: "Ada", email: "ada@example.com", roles: "exhibitor" } }
      contact = project.contacts.sole
      post api_v1_contacts_path, headers:, as: :json, params: { contact: { user_id: "42", name: "Ada Lovelace" } }
      patch api_v1_contact_path(contact), headers:, as: :json, params: { contact: { unsubscribed: true } }
      delete api_v1_contact_path(contact), headers: headers

      created, renamed, unsubscribed, deleted = AuditEvent.order(:id)
      expect(created).to have_attributes(auditable_type: "Contact", auditable_id: contact.id, auditable_label: "Ada", action: "created",
                                         actor_name: "REST API", actor_email: nil, source: "api")
      expect(created.changeset).to include("external_id" => [ nil, "42" ], "email" => [ nil, "ada@example.com" ],
                                           "role_keys" => [ [], %w[exhibitor] ])
      expect(renamed.changeset).to eq("name" => [ "Ada", "Ada Lovelace" ])
      expect(unsubscribed.summary).to eq("Unsubscribed contact from emails")
      expect(deleted).to have_attributes(action: "deleted", auditable_label: "Ada Lovelace", source: "api")
    end

    it "logs nothing for reads, a rejected key or an invalid popup", :aggregate_failures do
      get api_v1_project_path, headers: headers
      get api_v1_popups_path, headers: { "Authorization" => "Bearer hc_sk_wrong" }
      post api_v1_popups_path, headers:, as: :json, params: { popup: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(AuditEvent.count).to eq(0)
    end
  end

  describe "the widget" do
    let(:token) { widget_token(project) }

    it "logs nothing for an answer to an NPS survey", :aggregate_failures do
      survey = create(:nps_survey, :active, :worded, project: project)
      get project_path(project)
      post widget_nps_survey_response_path(project.widget_key, survey, token: token), params: { score: 9 }
      patch widget_nps_survey_response_path(project.widget_key, survey, token: token), params: { comment: "Great" }

      expect(response).to have_http_status(:ok)
      expect(AuditEvent.count).to eq(0)
    end

    it "logs nothing for a contact it records", :aggregate_failures do
      get project_path(project)
      get widget_popup_path(project.widget_key, token: nil, visitor: WidgetHelpers::VISITOR, user_id: "42", name: "Ada",
                                                user_hash: Widget::VerifyIdentity.user_hash(project: project, user_id: "42"))

      expect(project.contacts.count).to eq(1)
      expect(AuditEvent.count).to eq(0)
    end

    it "logs nothing, even right after a staff request", :aggregate_failures do
      article = create(:article, :published, project: project, title: "Downloading your bill of lading")
      get project_path(project)
      post widget_conversation_messages_path(project.widget_key, token: token), params: { message: { body: "bill of lading" } }
      post widget_article_feedback_path(project.widget_key, article, reaction: "happy", token: token)
      post widget_chat_path(project.widget_key, token: token), params: { chat: { name: "Ada", email: "ada@example.com", message: "Help!" } }

      expect(response).to redirect_to(widget_chat_path(project.widget_key, token: token, path: nil))
      expect(project.chats.count).to eq(1)
      expect(AuditEvent.count).to eq(0)
      expect(Current.actor).to be_nil
    end
  end

  describe "the links in an email" do
    it "log nothing when someone unsubscribes, even right after a staff request", :aggregate_failures do
      delivery = create(:email_delivery, :sent, email_campaign: create(:email_campaign, :sent, project: project),
                                                contact: create(:contact, project: project))
      get project_path(project)
      post email_unsubscribe_path(token: delivery.token)

      expect(delivery.contact.reload).not_to be_subscribed
      expect(AuditEvent.count).to eq(0)
    end
  end

  it "doesn't credit later changes in the same process to the last request's actor" do
    get project_path(project)
    create(:collection, project: project)

    expect(AuditEvent.count).to eq(0)
  end
end
