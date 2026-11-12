module Projects
  # GitHub repositories whose docs the AI agent may quote. Saving one syncs it.
  class KnowledgeSourcesController < BaseController
    before_action :set_source, only: %i[edit update destroy]

    def index
      @sources = @project.knowledge_sources.ordered
    end

    def new
      @source = @project.knowledge_sources.new
    end

    def create
      @source = @project.knowledge_sources.new(source_params)
      if @source.save
        SyncKnowledgeSourceJob.perform_later(@source)
        redirect_to project_knowledge_sources_path(@project), notice: "Repository added. Syncing its docs…"
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @source.update(source_params)
        SyncKnowledgeSourceJob.perform_later(@source)
        redirect_to project_knowledge_sources_path(@project), notice: "Repository saved. Syncing its docs…"
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @source.destroy!
      redirect_to project_knowledge_sources_path(@project), notice: "Repository removed, with its docs.", status: :see_other
    end

    private

    def set_source
      @source = @project.knowledge_sources.find(params[:id])
    end

    # A blank token keeps the one saved (it's never shown back); "Remove" clears it.
    def source_params
      attributes = params.expect(knowledge_source: [ :name, :repository, :branch, :paths_text, :access_token, :remove_access_token ])
      remove = attributes.delete(:remove_access_token) == "1"
      attributes.delete(:access_token) if attributes[:access_token].blank?
      remove ? attributes.merge(access_token: nil) : attributes
    end
  end
end
