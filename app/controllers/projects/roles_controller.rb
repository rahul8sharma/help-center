module Projects
  # The roles articles can be limited to (Article#roles). Sites name a visitor's
  # roles by key in HelpCenter("identify").
  class RolesController < BaseController
    before_action :set_role, only: %i[edit update destroy]

    def index
      @pagination = Pagination.new(@project.roles.ordered, page: params[:page])
      @roles = @pagination.records
      @article_counts = ArticleRole.where(role: @roles).group(:role_id).count
    end

    def new
      @role = @project.roles.new
    end

    def create
      @role = @project.roles.new(role_params)
      if @role.save
        redirect_to project_roles_path(@project), notice: "Role created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @role.update(role_params)
        redirect_to project_roles_path(@project), notice: "Role updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @role.destroy!
      redirect_to project_roles_path(@project), notice: "Role deleted.", status: :see_other
    end

    private

    def set_role
      @role = @project.roles.find(params[:id])
    end

    def role_params
      params.expect(role: [ :name, :key ])
    end
  end
end
