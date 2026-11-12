module Inbox
  # Saved replies: each project's canned answers for the composer, in the order they're offered.
  class SavedRepliesController < BaseController
    before_action :set_saved_reply, only: %i[edit update destroy]

    def index
      @project_filter = Project.find_by(slug: params[:project]) if params[:project].present?
      replies = SavedReply.includes(:project).joins(:project).order("projects.name", :position, :title)
      @saved_replies = @project_filter ? replies.where(project: @project_filter) : replies
      @projects = Project.order(:name)
    end

    def new
      @saved_reply = SavedReply.new(project: Project.find_by(slug: params[:project]) || Project.order(:name).first)
    end

    def create
      @saved_reply = SavedReply.new(saved_reply_params)
      if @saved_reply.save
        redirect_to inbox_saved_replies_path(project: @saved_reply.project.slug), notice: "Saved reply added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @saved_reply.update(saved_reply_params)
        redirect_to inbox_saved_replies_path(project: @saved_reply.project.slug), notice: "Saved reply updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @saved_reply.destroy!
      redirect_to inbox_saved_replies_path(project: @saved_reply.project.slug), notice: "Saved reply deleted.", status: :see_other
    end

    private

    def set_saved_reply
      @saved_reply = SavedReply.find(params[:id])
    end

    def saved_reply_params = params.expect(saved_reply: %i[project_id title body position])
  end
end
