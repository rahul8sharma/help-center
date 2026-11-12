module Inbox
  # The Inbox's three panes: views and projects, the list of chats, and one chat with the visitor's
  # details. Lists keep their view, project and search in every link. Opening a chat marks it read.
  class ChatsController < BaseController
    PER_PAGE = 30

    before_action :load_list

    def index
    end

    def show
      @chat = Chat.includes(:project, :assignee, :contact).find(params[:id])
      @chat.mark_read_by_team!
      @messages = @chat.messages.includes(:teammate).to_a
      @saved_replies = @chat.project.saved_replies.ordered
      @teammates = Teammate.ordered
      @earlier_chats = Chat.where(project: @chat.project, viewer: @chat.viewer).where.not(id: @chat.id).order(created_at: :desc).limit(5)
      @bot_questions = @chat.project.conversations.find_by(viewer: @chat.viewer)&.messages&.visitor&.order(created_at: :desc)&.limit(5).to_a
    end

    private

    def load_list
      @view = Chat::VIEWS.key?(params[:view]) ? params[:view] : "open"
      @project_filter = Project.find_by(slug: params[:project]) if params[:project].present?
      chats = Chat.in_view(@view, current_teammate).includes(:project, :assignee).recent_first
      chats = chats.where(project: @project_filter) if @project_filter
      chats = chats.matching(params[:q]) if params[:q].present?
      @pagination = Pagination.new(chats, page: params[:page], per_page: PER_PAGE)
      @chats = @pagination.records
      @counts = Chat::VIEWS.keys.excluding("closed").index_with { |view| Chat.in_view(view, current_teammate).count }
      @project_counts = Chat.open.group(:project_id).count
      @projects = Project.order(:name)
    end
  end
end
