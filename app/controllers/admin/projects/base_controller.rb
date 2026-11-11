module Admin
  module Projects
    # Everything nested under /admin/projects/:project_slug.
    class BaseController < Admin::BaseController
      before_action :set_project

      private

      def set_project
        @project = Project.find_by!(slug: params[:project_slug])
        authorize! :read, @project
      end
    end
  end
end
