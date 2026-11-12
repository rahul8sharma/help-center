module Projects
  module AiAgents
    # Checks the saved model server answers and has the chosen model.
    class ConnectionTestsController < BaseController
      def create
        agent = @project.ai_agent_settings
        models = agent.client.models
        if models.any? { |model| model == agent.model || model.delete_suffix(":latest") == agent.model }
          redirect_to project_ai_agent_path(@project), notice: "Connected: #{agent.model} is ready."
        else
          redirect_to project_ai_agent_path(@project),
                      alert: "Connected, but the server doesn't have #{agent.model}. With Ollama, run: ollama pull #{agent.model}"
        end
      rescue Ai::Client::Error => e
        redirect_to project_ai_agent_path(@project), alert: e.message
      end
    end
  end
end
