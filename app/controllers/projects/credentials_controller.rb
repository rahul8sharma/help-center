module Projects
  # Regenerates one of the project's keys (Project::CREDENTIALS) from the Settings page.
  class CredentialsController < BaseController
    NOTICES = {
      "widget_key" => "New widget key issued. Update the snippet on every site that embeds this widget.",
      "identity_secret" => "New identity secret issued. Update every server that signs user hashes; until then, visitors show as unverified.",
      "api_key" => "New API key issued. The old key stopped working; update every server that calls the API."
    }.freeze

    def update
      credential = params[:id]
      raise ActiveRecord::RecordNotFound unless Project::CREDENTIALS.include?(credential)

      @project.regenerate_credential!(credential)
      redirect_to project_settings_path(@project), notice: NOTICES.fetch(credential), status: :see_other
    end
  end
end
