module Api
  module V1
    # GET /api/v1/project: the project the API key belongs to (also a quick way to check a key).
    class ProjectsController < BaseController
      def show
        render json: { data: ProjectSerializer.call(@project) }
      end
    end
  end
end
