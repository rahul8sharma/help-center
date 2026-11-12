module Projects
  # Everything nested under /projects/:project_slug.
  class BaseController < ApplicationController
    include AuditActor

    layout "project"
    before_action :set_project

    private

    def set_project
      @project = Project.find_by!(slug: params[:project_slug])
    end
  end
end
