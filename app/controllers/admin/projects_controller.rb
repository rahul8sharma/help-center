module Admin
  class ProjectsController < BaseController
    load_and_authorize_resource find_by: :slug, id_param: :slug

    def index
      @projects = @projects.alphabetical
    end

    def show
      @articles_by_status = @project.articles.group(:status).count
    end

    def new
    end

    def create
      if @project.save
        redirect_to admin_project_path(@project), notice: "Project created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @project.update(project_params)
        redirect_to admin_project_path(@project), notice: "Project updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @project.destroy!
      redirect_to admin_projects_path, notice: "Project deleted.", status: :see_other
    end

    private

    def project_params
      params.expect(project: [ :name, :slug, :description, :brand_color, :support_email, :allowed_origins_text, :published, :logo ])
    end
  end
end
