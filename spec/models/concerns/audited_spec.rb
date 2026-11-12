require "rails_helper"

RSpec.describe Audited do
  let(:project) { create(:project, name: "OneView") }
  let(:hidden) { [ AuditEvent::REDACTED, AuditEvent::REDACTED ] }

  def as_staff(&) = Current.set(actor: Actor.staff, &)

  def last_event = AuditEvent.order(:id).last

  it "writes nothing without an actor (seeds, the console, the widget)" do
    expect do
      article = create(:article, project: project)
      article.update!(title: "Changed")
      article.destroy!
    end.not_to change(AuditEvent, :count)
  end

  describe "on create" do
    it "credits the actor, with each field it was created with", :aggregate_failures do
      article = as_staff { create(:article, project: project, title: "Badges", summary: "Print them") }

      expect(last_event).to have_attributes(
        project: project, auditable_type: "Article", auditable_id: article.id, auditable_label: "Badges",
        action: "created", actor_name: "Rahul Sharma", actor_email: "rahul.sharma@saksoft.com", source: "staff"
      )
      expect(last_event.changeset).to include(
        "title" => [ nil, "Badges" ], "summary" => [ nil, "Print them" ], "slug" => [ nil, "badges" ],
        "body" => [ nil, "Some helpful words." ]
      )
    end

    it "leaves out bookkeeping fields and values that are blank either way", :aggregate_failures do
      article = as_staff { create(:article, project: project, summary: "") }

      expect(last_event.changeset.keys).not_to include(*Audited::IGNORED, "summary")
      expect(article.body_plain).to be_present
    end

    it "credits the REST API", :aggregate_failures do
      Current.set(actor: Actor.api) { create(:collection, project: project, name: "Billing") }

      expect(last_event).to have_attributes(auditable_type: "Collection", auditable_label: "Billing",
                                            actor_name: "REST API", actor_email: nil, source: "api")
    end

    it "hides the AI pieces' secrets: API key, token, connection and signing secret", :aggregate_failures do
      as_staff { create(:ai_agent, project:, api_key: "sk-secret") }
      expect(last_event.changeset).to include("api_key" => hidden)
      as_staff { create(:knowledge_source, project:, access_token: "ghp_secret") }
      expect(last_event.changeset).to include("access_token" => hidden)
      as_staff { create(:data_connector, :api, project:) }
      expect(last_event.changeset).to include("connection_url" => hidden, "signing_secret" => hidden)
      expect(AuditEvent.pluck(:changeset).to_json).not_to include("sk-secret", "ghp_secret", "portal.example.com/api", "a-signing-secret")
    end

    it "logs a project in its own log, named by its name, with its keys hidden", :aggregate_failures do
      created = as_staff { create(:project, name: "Expo") }

      expect(last_event).to have_attributes(project: created, auditable_type: "Project", auditable_id: created.id,
                                            auditable_label: "Expo", action: "created")
      expect(last_event.changeset).to include("name" => [ nil, "Expo" ], "widget_key" => hidden,
                                              "identity_secret" => hidden, "api_key" => hidden)
      expect(last_event.changeset.to_s).not_to include(created.widget_key, created.identity_secret, created.api_key)
    end

    it "names a role by its name" do
      as_staff { create(:role, project: project, name: "Exhibitor") }

      expect(last_event).to have_attributes(auditable_type: "Role", auditable_label: "Exhibitor",
                                            changeset: { "name" => [ nil, "Exhibitor" ], "key" => [ nil, "exhibitor" ] })
    end
  end

  describe "on update" do
    # Reloaded, as a request would load it.
    let!(:article) { create(:article, project: project, title: "Badges", summary: "Old").reload }

    it "records each changed field before and after", :aggregate_failures do
      as_staff { article.update!(summary: "New", status: :published) }

      expect(last_event).to have_attributes(action: "updated", auditable_label: "Badges")
      expect(last_event.changeset).to eq("summary" => %w[Old New], "status" => %w[draft published],
                                         "published_at" => [ nil, article.published_at.utc.iso8601 ])
    end

    it "names the record as it is after the change" do
      as_staff { article.update!(title: "Badges and lanyards") }

      expect(last_event).to have_attributes(auditable_label: "Badges and lanyards",
                                            changeset: { "title" => [ "Badges", "Badges and lanyards" ] })
    end

    it "records a change of the Action Text body as plain text", :aggregate_failures do
      as_staff { article.update!(body: "<p>Fresh <strong>words</strong>.</p>") }

      expect(last_event.changeset).to eq("body" => [ "Some helpful words.", "Fresh words." ])
    end

    it "skips a save that changes nothing anyone needs to see", :aggregate_failures do
      expect do
        as_staff do
          article.update!(position: 4)
          article.update!(summary: "Old")
          article.touch
        end
      end.not_to change(AuditEvent, :count)
    end

    it "skips a change from nothing to blank" do
      article.update_column(:summary, nil)

      expect { as_staff { article.reload.update!(summary: "") } }.not_to change(AuditEvent, :count)
    end

    it "shortens long values and labels", :aggregate_failures do
      long = "x" * 400
      as_staff { article.update!(title: long, summary: long) }

      expect(last_event.auditable_label.length).to eq(Audited::MAX_VALUE_LENGTH)
      expect(last_event.changeset["summary"].last).to eq("#{"x" * 297}...")
    end

    it "stores times in UTC" do
      popup = create(:popup, project: project).reload
      starts_at = Time.find_zone("Asia/Kolkata").local(2026, 12, 1, 9, 30)
      as_staff { popup.update!(starts_at: starts_at) }

      expect(last_event.changeset).to eq("starts_at" => [ nil, "2026-12-01T04:00:00Z" ])
    end

    it "keeps numbers and booleans as they are" do
      popup = create(:popup, project: project).reload
      as_staff { popup.update!(active: true, frequency: :limited, max_views: 5) }

      expect(last_event.changeset).to eq("active" => [ false, true ], "frequency" => %w[once limited], "max_views" => [ nil, 5 ])
    end

    it "records only that a key changed", :aggregate_failures do
      project.update!(api_key_last_used_at: 1.hour.ago)
      as_staff { project.regenerate_credential!(:api_key) }

      expect(last_event).to have_attributes(project: project, auditable_type: "Project", changeset: { "api_key" => hidden })
      expect(last_event.summary).to eq("Regenerated the API key")
    end

    it "records a new widget key the same way" do
      as_staff { project.regenerate_credential!(:widget_key) }

      expect(last_event.changeset).to eq("widget_key" => hidden)
    end

    it "doesn't log the REST API noting when its key was used" do
      expect { Current.set(actor: Actor.api) { project.record_api_use! } }.not_to change(AuditEvent, :count)
    end

    it "doesn't record the body again when the same instance is saved after a body change" do
      as_staff do
        article.update!(body: "<p>Fresh words.</p>")
        article.update!(title: "Renamed")
      end

      expect(last_event.changeset).to eq("title" => %w[Badges Renamed])
    end

    it "logs nothing for a save that fails" do
      expect { as_staff { article.update(title: "") } }.not_to change(AuditEvent, :count)
    end
  end

  describe "on destroy" do
    it "records what was deleted, under its project, without changes", :aggregate_failures do
      collection = create(:collection, project: project, name: "Billing")
      as_staff { collection.destroy! }

      expect(last_event).to have_attributes(project: project, auditable_type: "Collection", auditable_id: collection.id,
                                            auditable_label: "Billing", action: "deleted", changeset: {})
    end
  end
end
