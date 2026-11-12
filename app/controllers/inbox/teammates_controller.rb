module Inbox
  # The support team. Deleting a teammate unassigns their chats; the last one can't be deleted.
  class TeammatesController < BaseController
    skip_before_action :set_current_teammate, only: %i[new create]
    before_action :set_teammate, only: %i[edit update destroy]

    def index
      @teammates = Teammate.ordered
      @open_counts = Chat.open.group(:assignee_id).count
    end

    def new
      @teammate = Teammate.new
    end

    def create
      @teammate = Teammate.new(teammate_params)
      if @teammate.save
        cookies.signed.permanent[:teammate_id] = @teammate.id unless Teammate.where.not(id: @teammate.id).exists?
        redirect_to inbox_teammates_path, notice: "#{@teammate.name} added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @teammate.update(teammate_params)
        redirect_to inbox_teammates_path, notice: "#{@teammate.name} updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      return redirect_to(inbox_teammates_path, alert: "The Inbox needs at least one teammate.") if Teammate.count == 1

      @teammate.destroy!
      redirect_to inbox_teammates_path, notice: "#{@teammate.name} deleted. Their chats are unassigned.", status: :see_other
    end

    private

    def set_teammate
      @teammate = Teammate.find(params[:id])
    end

    def teammate_params = params.expect(teammate: %i[name email])
  end
end
