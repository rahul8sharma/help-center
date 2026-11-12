module Projects
  # The AI agent's settings: on or off, the model server and model, tone and guidance.
  class AiAgentsController < BaseController
    def show
      @agent = @project.ai_agent_settings
    end

    def update
      @agent = @project.ai_agent_settings
      if @agent.update(agent_params)
        redirect_to project_ai_agent_path(@project), notice: "AI agent saved."
      else
        render :show, status: :unprocessable_content
      end
    end

    private

    # A blank API key keeps the one saved (it's never shown back); "Remove" clears it.
    def agent_params
      attributes = params.expect(ai_agent: [ :enabled, :name, :endpoint_url, :model, :api_key, :remove_api_key, :tone, :guidance, :use_articles ])
      remove = attributes.delete(:remove_api_key) == "1"
      attributes.delete(:api_key) if attributes[:api_key].blank?
      remove ? attributes.merge(api_key: nil) : attributes
    end
  end
end
