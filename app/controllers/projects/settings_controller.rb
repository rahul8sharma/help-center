module Projects
  # The project's keys and IDs (each one regenerable), security settings and status.
  class SettingsController < BaseController
    def show
    end

    def update
      @project.update!(params.expect(project: [ :require_verified_identity ]))
      redirect_to project_settings_path(@project), notice: "Security settings saved."
    end
  end
end
