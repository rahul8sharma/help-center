require "rails_helper"

RSpec.describe AuditEvent do
  describe "associations and validations" do
    subject { build(:audit_event) }

    it { is_expected.to belong_to(:project) }
    it { is_expected.to validate_inclusion_of(:auditable_type).in_array(described_class::TYPES.keys) }
    it { is_expected.to validate_presence_of(:auditable_id) }
    it { is_expected.to validate_presence_of(:auditable_label) }
    it { is_expected.to validate_presence_of(:actor_name) }

    it do
      expect(subject).to define_enum_for(:action)
        .with_values(created: "created", updated: "updated", deleted: "deleted")
        .backed_by_column_of_type(:string)
        .validating
    end

    it do
      expect(subject).to define_enum_for(:source)
        .with_values(staff: "staff", api: "api")
        .backed_by_column_of_type(:string)
        .with_prefix(:from)
        .validating
    end

    it "needs no actor email (the REST API has none)" do
      expect(build(:audit_event, :from_api)).to be_valid
    end

    it "is deleted with its project" do
      event = create(:audit_event)

      expect { event.project.destroy! }.to change(described_class, :count).by(-1)
    end
  end

  describe ".newest_first" do
    it "orders by time, then by id for events in the same instant" do
      project = create(:project)
      freeze_time do
        older = create(:audit_event, project: project, created_at: 1.hour.ago)
        first = create(:audit_event, project: project)
        second = create(:audit_event, project: project)

        expect(described_class.newest_first).to eq([ second, first, older ])
      end
    end
  end

  describe "#type_name" do
    it "names each type, with the project as its settings", :aggregate_failures do
      expect(build(:audit_event, auditable_type: "Article").type_name).to eq("Article")
      expect(build(:audit_event, auditable_type: "Role").type_name).to eq("Role")
      expect(build(:audit_event, auditable_type: "NpsSurvey").type_name).to eq("NPS survey")
      expect(build(:audit_event, auditable_type: "EmailCampaign").type_name).to eq("Email")
      expect(build(:audit_event, auditable_type: "Contact").type_name).to eq("Contact")
      expect(build(:audit_event, auditable_type: "Project").type_name).to eq("Project settings")
      expect(build(:audit_event, auditable_type: "AiAgent").type_name).to eq("AI agent")
      expect(build(:audit_event, auditable_type: "KnowledgeSource").type_name).to eq("Knowledge source")
      expect(build(:audit_event, auditable_type: "DataConnector").type_name).to eq("Data connector")
      expect(build(:audit_event, auditable_type: "DataQuery").type_name).to eq("Data lookup")
    end
  end

  describe "database constraints" do
    it "accepts every type" do
      expect { described_class::TYPES.each_key { |type| create(:audit_event, auditable_type: type) } }
        .to change(described_class, :count).by(described_class::TYPES.size)
    end

    it "refuses an unknown type" do
      expect { create(:audit_event).update_columns(auditable_type: "Message") }
        .to raise_error(ActiveRecord::StatementInvalid, /audit_events_auditable_type_check/)
    end
  end

  describe "#summary" do
    def summary(**attributes) = build(:audit_event, **attributes).summary

    it "says what happened to which type", :aggregate_failures do
      expect(summary(action: :created, auditable_type: "Article")).to eq("Created article")
      expect(summary(action: :updated, auditable_type: "Collection", changeset: { "name" => %w[A B] })).to eq("Updated collection")
      expect(summary(action: :deleted, auditable_type: "Popup")).to eq("Deleted popup")
      expect(summary(action: :updated, auditable_type: "NpsSurvey", changeset: { "name" => %w[A B] })).to eq("Updated NPS survey")
      expect(summary(action: :created, auditable_type: "Project")).to eq("Created project settings")
      expect(summary(action: :updated, auditable_type: "Project", changeset: { "name" => %w[A B] })).to eq("Updated project settings")
    end

    it "keeps the NPS acronym in capitals" do
      expect(summary(action: :created, auditable_type: "NpsSurvey")).to eq("Created NPS survey")
    end

    it "keeps the AI acronym in capitals, and lowercases the AI pieces", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "AiAgent", changeset: { "enabled" => [ false, true ] })).to eq("Updated AI agent")
      expect(summary(action: :created, auditable_type: "KnowledgeSource")).to eq("Created knowledge source")
      expect(summary(action: :deleted, auditable_type: "DataQuery")).to eq("Deleted data lookup")
    end

    it "says an email was sent, scheduled or unscheduled, by the status it moved to", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "EmailCampaign", changeset: { "status" => %w[draft sending] })).to eq("Sent email")
      expect(summary(action: :updated, auditable_type: "EmailCampaign", changeset: { "status" => %w[scheduled sending] }))
        .to eq("Sent email")
      expect(summary(action: :updated, auditable_type: "EmailCampaign",
                     changeset: { "status" => %w[draft scheduled], "scheduled_at" => [ nil, "2026-12-01T09:00:00Z" ] }))
        .to eq("Scheduled email")
      expect(summary(action: :updated, auditable_type: "EmailCampaign", changeset: { "status" => %w[scheduled draft] }))
        .to eq("Unscheduled email")
    end

    it "is a plain update or create of an email otherwise", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "EmailCampaign", changeset: { "name" => %w[A B] })).to eq("Updated email")
      expect(summary(action: :updated, auditable_type: "EmailCampaign", changeset: { "status" => %w[sending sent] })).to eq("Updated email")
      expect(summary(action: :created, auditable_type: "EmailCampaign", changeset: { "status" => [ nil, "draft" ] })).to eq("Created email")
      expect(summary(action: :deleted, auditable_type: "EmailCampaign")).to eq("Deleted email")
    end

    it "says a contact was unsubscribed from or resubscribed to emails", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "Contact", changeset: { "unsubscribed_at" => [ nil, "2026-11-12T12:00:00Z" ] }))
        .to eq("Unsubscribed contact from emails")
      expect(summary(action: :updated, auditable_type: "Contact", changeset: { "unsubscribed_at" => [ "2026-11-12T12:00:00Z", nil ] }))
        .to eq("Resubscribed contact to emails")
    end

    it "is a plain change of a contact otherwise", :aggregate_failures do
      changeset = { "unsubscribed_at" => [ nil, "2026-11-12T12:00:00Z" ], "name" => %w[A B] }

      expect(summary(action: :updated, auditable_type: "Contact", changeset: changeset)).to eq("Updated contact")
      expect(summary(action: :created, auditable_type: "Contact", changeset: { "unsubscribed_at" => [ nil, "2026-11-12T12:00:00Z" ] }))
        .to eq("Created contact")
      expect(summary(action: :deleted, auditable_type: "Contact")).to eq("Deleted contact")
    end

    it "names a regenerated key", :aggregate_failures do
      hidden = [ described_class::REDACTED, described_class::REDACTED ]

      expect(summary(action: :updated, auditable_type: "Project", changeset: { "widget_key" => hidden })).to eq("Regenerated the widget key")
      expect(summary(action: :updated, auditable_type: "Project", changeset: { "identity_secret" => hidden }))
        .to eq("Regenerated the identity secret")
      expect(summary(action: :updated, auditable_type: "Project", changeset: { "api_key" => hidden, "name" => %w[A B] }))
        .to eq("Regenerated the API key")
    end

    it "lists several regenerated keys in a sentence" do
      hidden = [ described_class::REDACTED, described_class::REDACTED ]
      changeset = { "widget_key" => hidden, "identity_secret" => hidden, "api_key" => hidden }

      expect(summary(action: :updated, auditable_type: "Project", changeset: changeset))
        .to eq("Regenerated the widget key, identity secret, and API key")
    end

    it "doesn't call a project's key regenerated when it was created with it" do
      expect(summary(action: :created, auditable_type: "Project", changeset: { "api_key" => %w[[hidden] [hidden]] }))
        .to eq("Created project settings")
    end

    it "says when the project was switched on or off", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "Project", changeset: { "enabled" => [ false, true ] })).to eq("Enabled the project")
      expect(summary(action: :updated, auditable_type: "Project", changeset: { "enabled" => [ true, false ] })).to eq("Disabled the project")
    end

    it "is a plain update when enabled changed along with other fields" do
      changeset = { "enabled" => [ true, false ], "name" => %w[A B] }

      expect(summary(action: :updated, auditable_type: "Project", changeset: changeset)).to eq("Updated project settings")
    end

    it "only treats a project's keys and status specially", :aggregate_failures do
      expect(summary(action: :updated, auditable_type: "Popup", changeset: { "enabled" => [ true, false ] })).to eq("Updated popup")
      expect(summary(action: :updated, auditable_type: "Article", changeset: { "api_key" => %w[a b] })).to eq("Updated article")
    end
  end

  describe "#changes_list" do
    it "is empty without changes" do
      expect(build(:audit_event, :deleted).changes_list).to eq([])
    end

    it "labels each field and formats each value ready to show" do
      changeset = {
        "title" => [ "Old", "New" ],
        "summary" => [ nil, "Short" ],
        "footer_text" => [ "Bye", "" ],
        "allowed_origins" => [ [], [ "https://a.example.com", "https://b.example.com" ] ],
        "active" => [ false, true ],
        "require_verified_identity" => [ true, false ],
        "max_views" => [ 2, 5 ]
      }

      expect(build(:audit_event, :updated, changeset: changeset).changes_list).to eq([
        [ "Title", "Old", "New" ],
        [ "Summary", "(empty)", "Short" ],
        [ "Footer text", "Bye", "(empty)" ],
        [ "Allowed origins", "(empty)", "https://a.example.com, https://b.example.com" ],
        [ "Active", "Off", "On" ],
        [ "Require verified identity", "On", "Off" ],
        [ "Max views", "2", "5" ]
      ])
    end
  end
end
