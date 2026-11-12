require "rails_helper"

RSpec.describe "Integration and Settings" do
  let(:project) { create(:project, name: "OneView") }

  # Headless Chrome has no clipboard permission; keep what Copy writes so the spec can read it.
  def capture_clipboard
    page.execute_script(<<~JS)
      window.copied = null;
      Object.defineProperty(navigator, "clipboard", { value: { writeText: (text) => { window.copied = text; return Promise.resolve(); } } });
    JS
  end

  it "switches code samples by language and copies the one showing", :aggregate_failures do
    visit project_integration_path(project)
    install = find("[role=radiogroup][aria-label='Install the widget']").ancestor(".code-tabs")

    expect(install).to have_text(%(data-key="#{project.widget_key}"))
    expect(install).to have_no_text("useEffect")

    install.find("label", text: "React").click
    expect(install).to have_text("useEffect")
    expect(install).to have_no_text("<!-- On every page")

    capture_clipboard
    install.find("button[aria-label='Copy the React code']").click
    expect(install).to have_button("Copied")
    expect(page.evaluate_script("window.copied")).to include("export function HelpCenterWidget", project.widget_key)
  end

  it "shows a secret only when asked, copies it, and regenerates the API key", :aggregate_failures do
    visit project_settings_path(project)
    old_key = project.api_key

    expect(page).to have_no_text(old_key)
    capture_clipboard
    find("button[aria-label='Copy API key']").click
    expect(page.evaluate_script("window.copied")).to eq(old_key)

    within(find("p", text: /\AAPI key/).ancestor(".grid")) { find("summary", text: "Show").click }
    expect(page).to have_text(old_key)

    accept_confirm { find("button[aria-label='Regenerate API key']").click }
    expect(page).to have_text("New API key issued.")
    expect(project.reload.api_key).not_to eq(old_key)
  end
end
