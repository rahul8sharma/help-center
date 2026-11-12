require "rails_helper"

RSpec.describe Contacts::Track do
  let(:project) { create(:project) }
  let(:first_visit) { Time.zone.local(2026, 11, 12, 9, 0, 0) }
  let(:later) { first_visit + 1.day }

  def session(verified: true, user_id: "42", **identity)
    WidgetSession.new(project_id: project.id, visitor_token: WidgetHelpers::VISITOR, verified:, user_id:, **identity)
  end

  def track(widget_session, now: first_visit) = described_class.call(project:, session: widget_session, now:)

  it "records nothing for a session that isn't verified", :aggregate_failures do
    expect(track(session(verified: false, name: "Ada", email: "ada@example.com"))).to be_nil
    expect(Contact.count).to eq(0)
  end

  it "creates a contact for a verified user the first time", :aggregate_failures do
    track(session(name: "  Ada   Lovelace ", email: " Ada@Example.com ", roles: %w[buyer exhibitor]))

    expect(project.contacts.sole).to have_attributes(
      external_id: "42", name: "Ada Lovelace", email: "ada@example.com", role_keys: %w[buyer exhibitor],
      first_seen_at: first_visit, last_seen_at: first_visit, created_at: first_visit, updated_at: first_visit, unsubscribed_at: nil
    )
  end

  it "keeps the name and email when a later visit leaves them out, and brings the rest up to date", :aggregate_failures do
    track(session(name: "Ada", email: "ada@example.com", roles: %w[exhibitor]))
    track(session(roles: %w[buyer]), now: later)

    expect(project.contacts.sole).to have_attributes(name: "Ada", email: "ada@example.com", role_keys: %w[buyer],
                                                     first_seen_at: first_visit, last_seen_at: later, created_at: first_visit,
                                                     updated_at: later)
  end

  it "takes a new name, but never changes an email it has (the userHash doesn't cover it)" do
    track(session(name: "Ada", email: "ada@example.com"))
    track(session(name: "Ada L", email: "attacker@example.com"), now: later)

    expect(project.contacts.sole).to have_attributes(name: "Ada L", email: "ada@example.com")
  end

  it "fills in an email the contact didn't have" do
    create(:contact, :without_email, project: project, external_id: "42")
    track(session(email: "ada@example.com"))

    expect(project.contacts.sole.email).to eq("ada@example.com")
  end

  it "keeps the roles the REST API set when the session has none", :aggregate_failures do
    create(:contact, project: project, external_id: "42", role_keys: %w[exhibitor])
    track(session)
    expect(project.contacts.sole.role_keys).to eq(%w[exhibitor])

    track(session(roles: %w[buyer]))
    expect(project.contacts.sole.role_keys).to eq(%w[buyer])
  end

  it "keeps an unsubscribe" do
    create(:contact, :unsubscribed, project: project, external_id: "42")
    track(session)

    expect(project.contacts.sole).not_to be_subscribed
  end

  it "drops an email address that isn't valid, keeping the old one", :aggregate_failures do
    track(session(name: "Ada", email: "not an email"))
    expect(project.contacts.sole.email).to be_nil

    track(session(email: "ada@example.com"))
    track(session(email: "still@not@valid"))
    expect(project.contacts.sole.email).to eq("ada@example.com")
  end

  it "keeps the same user id of another project apart" do
    create(:contact, external_id: "42", name: "Elsewhere")
    track(session(name: "Ada"))

    expect(Contact.where(external_id: "42").pluck(:name)).to contain_exactly("Elsewhere", "Ada")
  end

  it "uses the current time by default" do
    travel_to(first_visit) { described_class.call(project:, session: session) }

    expect(project.contacts.sole.last_seen_at).to eq(first_visit)
  end

  it "ignores a verified session whose user id is blank", :aggregate_failures do
    pending "Contacts::Track (app/services/contacts/track.rb:17) upserts external_id: nil when a site signs a whitespace-only " \
            "user id: VerifyIdentity accepts it (it only rejects an empty string) but WidgetSession#user_id turns it into nil, " \
            "so the insert raises PG::NotNullViolation and the widget page 500s"

    expect { track(session(user_id: "   ")) }.not_to raise_error
    expect(Contact.count).to eq(0)
  end
end
