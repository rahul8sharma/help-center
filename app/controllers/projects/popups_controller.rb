module Projects
  # Popups: announcements shown over the pages of the sites that embed the widget
  # (see Popup and Widget::ShowPopup). The show page is a preview.
  class PopupsController < BaseController
    before_action :set_popup, only: %i[show edit update destroy]

    def index
      @pagination = Pagination.new(@project.popups.newest_first.includes(:roles), page: params[:page])
      @popups = @pagination.records
      @view_counts = PopupView.where(popup: @popups).group(:popup_id).pluck(:popup_id, Arel.sql("COUNT(*)"), Arel.sql("SUM(views_count)"))
                              .to_h { |popup_id, people, views| [ popup_id, [ people, views ] ] }
      @role_count = @project.roles.count
    end

    def show
      @people, @views = @popup.views.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(views_count), 0)"))
    end

    def new
      @popup = @project.popups.new
    end

    def create
      @popup = @project.popups.new(popup_params)
      if @popup.save
        redirect_to project_popup_path(@project, @popup), notice: @popup.active? ? "Popup created and active." : "Popup created. It's inactive until you activate it."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @popup.update(popup_params)
        redirect_to project_popup_path(@project, @popup), notice: "Popup updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @popup.destroy!
      redirect_to project_popups_path(@project), notice: "Popup deleted.", status: :see_other
    end

    private

    def set_popup
      @popup = @project.popups.find(params[:id])
    end

    def popup_params
      params.expect(popup: [ :title, :body, :footer_text, :link_label, :link_url, :audience, :frequency, :max_views,
                             :starts_at, :ends_at, :active, role_ids: [] ])
    end
  end
end
