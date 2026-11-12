require "rails_helper"

# A signed-in user of the host site becomes a contact when a page opens the widget or the
# popup frame (Contacts::Track), only with a valid userHash and only at the start of a session.
RSpec.describe "Widget contact tracking" do
  include_context "a widget project"

  let(:now) { Time.utc(2026, 11, 12, 12, 0) }

  # Each request starts afresh from the loader's parameters (no token carried over).
  def get_popup(**params) = get(widget_popup_path(project.widget_key, token: nil, path: nil, **params))

  def identity(user_id: "42", roles: [], **extra)
    { visitor: WidgetHelpers::VISITOR, user_id: user_id, roles: roles.join(","),
      user_hash: Widget::VerifyIdentity.user_hash(project: project, user_id: user_id, roles: roles), **extra }
  end

  it "records a verified user as a contact", :aggregate_failures do
    travel_to(now) { get_popup(**identity(roles: %w[exhibitor], name: "Ada Lovelace", email: "Ada@Example.com")) }

    expect(response).to have_http_status(:ok)
    expect(project.contacts.sole).to have_attributes(external_id: "42", name: "Ada Lovelace", email: "ada@example.com",
                                                     role_keys: %w[exhibitor], first_seen_at: now, last_seen_at: now)
  end

  it "notes each new page the user opens", :aggregate_failures do
    travel_to(now) { get_popup(**identity(name: "Ada")) }
    travel_to(now + 1.hour) { get widget_home_path(project.widget_key, **identity, token: nil, path: nil) }

    expect(project.contacts.sole).to have_attributes(name: "Ada", first_seen_at: now, last_seen_at: now + 1.hour)
  end

  it "doesn't track again within a session (a request carrying its token)" do
    travel_to(now) { get_popup(**identity) }
    token = widget_token(project, user_id: "42", verified: true)
    travel_to(now + 1.hour) { get widget_home_path(project.widget_key, token: token) }

    expect(project.contacts.sole.last_seen_at).to eq(now)
  end

  it "records nobody for a visitor who isn't signed in, or a userHash that doesn't match", :aggregate_failures do
    get_popup(visitor: WidgetHelpers::VISITOR)
    get_popup(**identity, user_hash: "forged", name: "Mallory")
    get_popup(**identity(roles: %w[exhibitor]), roles: "admin")

    expect(response).to have_http_status(:ok)
    expect(Contact.count).to eq(0)
  end

  it "records nobody when a disabled project's widget opens", :aggregate_failures do
    project.update!(enabled: false)
    get widget_home_path(project.widget_key, **identity, token: nil, path: nil)

    expect(response).to have_http_status(:not_found)
    expect(Contact.count).to eq(0)
  end

  it "records nobody when a disabled project's popup frame opens" do
    project.update!(enabled: false)
    get_popup(**identity)

    expect(Contact.count).to eq(0)
  end
end
