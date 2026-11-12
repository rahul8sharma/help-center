module Projects
  class CredentialsController < BaseController
    def update
      ::Projects::RotateWidgetCredentials.call(project: @project)
      redirect_to project_path(@project), notice: "New widget key and identity secret issued. Update every site that embeds this widget."
    end
  end
end
