module Projects
  # Copy a project: the form opens in a modal on the project list (a Turbo frame),
  # prefilled by BuildCopy; Duplicate saves it with the collections and articles.
  class CopiesController < BaseController
    include ProjectParams

    def new
      @copy = ::Projects::BuildCopy.call(project: @project)
    end

    def create
      @copy = ::Projects::Duplicate.call(project: @project, attributes: project_params)
      if @copy.persisted?
        redirect_to project_path(@copy), notice: "#{@project.name} copied. The copy has its own widget key and identity secret."
      else
        render :new, status: :unprocessable_content
      end
    end
  end
end
