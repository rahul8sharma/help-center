module Widget
  class HomesController < BaseController
    # The widget opens here; with the Home tab switched off it opens on the first tab that's on.
    def show
      return redirect_to(widget_tab_path(@project.widget_tabs.first)) unless @project.widget_tab?("home")

      @conversation = current_conversation if @project.widget_tab?("ask")
    end
  end
end
