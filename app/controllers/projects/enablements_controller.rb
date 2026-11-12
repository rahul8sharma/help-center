module Projects
  # Switches a project on (create) or off (destroy) instead of deleting it. A disabled
  # project stays editable here; its widget only says help isn't available.
  class EnablementsController < BaseController
    def create
      @project.update!(enabled: true)
      redirect_back_or_to project_path(@project), notice: "#{@project.name} enabled. Its widget is live again."
    end

    def destroy
      @project.update!(enabled: false)
      redirect_back_or_to project_path(@project), notice: "#{@project.name} disabled. Its widget now says help isn't available.",
                                                  status: :see_other
    end
  end
end
