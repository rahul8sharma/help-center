class ProjectsController < ApplicationController
  include ProjectParams
  include AuditActor

  layout -> { "project" if action_name == "show" }
  before_action :set_project, only: %i[show edit update]

  def index
    @projects = Project.alphabetical
    @article_counts = Article.group(:project_id).count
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


  private

  def set_project
    @project = Project.find_by!(slug: params[:slug])
  end
end
