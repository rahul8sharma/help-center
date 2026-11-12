class ProjectsController < ApplicationController
  layout -> { "project" if action_name == "show" }
  before_action :set_project, only: %i[show edit update destroy]

  def index
    @projects = Project.alphabetical
  end

  def show
    @articles_by_status = @project.articles.group(:status).count
  end

  def new
    @project = Project.new
  end

  def create
    @project = Project.new(project_params)
    if @project.save
      redirect_to project_path(@project), notice: "Project created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @project.update(project_params)
      redirect_to project_path(@project), notice: "Project updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @project.destroy!
    redirect_to projects_path, notice: "Project deleted.", status: :see_other
  end

  private

  def set_project
    @project = Project.find_by!(slug: params[:slug])
  end

  def project_params
    params.expect(project: [ :name, :description, :brand_color, :support_email, :allowed_origins_text, :logo ])
  end
end
