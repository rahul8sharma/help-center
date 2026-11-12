module Projects
  class CopiesController < BaseController
    def create
      copy = ::Projects::Duplicate.call(project: @project)
      redirect_to project_path(copy), notice: "#{@project.name} copied. The copy has its own widget key and identity secret."
    end
  end
end
