module Projects
  module KnowledgeSources
    class SyncsController < BaseController
      def create
        source = @project.knowledge_sources.find(params[:knowledge_source_id])
        SyncKnowledgeSourceJob.perform_later(source)
        redirect_to project_knowledge_sources_path(@project), notice: "Syncing #{source.name}…"
      end
    end
  end
end
