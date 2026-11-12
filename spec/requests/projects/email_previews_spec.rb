require "rails_helper"

RSpec.describe "Email live preview" do
  let(:project) { create(:project, name: "OneView") }
  let(:exhibitor) { create(:role, project: project, key: "exhibitor") }

  def preview(params = {}) = post(project_email_preview_path(project), params:, as: :turbo_stream)

  it "replaces the preview with the email as built from the form, saving nothing", :aggregate_failures do
    contact = create(:contact, project: project, name: "Ada Lovelace", email: "ada@example.com")
    expect do
      preview(email_campaign: { name: "Launch", subject: "Hi {{first_name}}", from_name: "The team", preheader: "For {{name}}",
                                body: "<div>Hello</div>" }, contact_id: contact.id)
    end.not_to change(EmailCampaign, :count)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    assert_select "turbo-stream[action=replace][target=email_preview] template" do
      assert_select "#email_preview p", text: "Hi Ada"
      assert_select "#email_preview p", text: "For Ada Lovelace"
      assert_select "#email_preview span.font-semibold", text: "The team"
      assert_select "#email_preview p", text: /To ada@example.com/
      assert_select "#email_preview p", text: /Goes to\s+1 contact/
    end
  end

  it "counts only the chosen roles of the project, and warns of unknown variables", :aggregate_failures do
    create(:contact, project: project, role_keys: %w[exhibitor])
    create(:contact, :without_email, project: project, role_keys: %w[exhibitor])
    create(:contact, project: project, role_keys: %w[buyer])
    other_role = create(:role, key: "buyer")
    preview(email_campaign: { subject: "{{frist_name}}", audience: "restricted", role_ids: [ "", exhibitor.id, other_role.id ] })

    assert_select "#email_preview p", text: /Goes to\s+1 contact\s+\(1 more in its audience/
    assert_select "#email_preview p[role=status]", text: /Not a variable: \{\{frist_name\}\}/
  end

  it "shows an empty email before anything is typed" do
    preview

    assert_select "#email_preview p", text: "Your subject"
  end
end
