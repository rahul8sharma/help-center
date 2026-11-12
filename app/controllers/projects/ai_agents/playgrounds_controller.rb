module Projects
  module AiAgents
    # Try the AI agent before switching it on, like Intercom's "Test Fin": ask a question, as an
    # anonymous visitor or as a user id and roles of the site, and see the answer and what it used.
    class PlaygroundsController < BaseController
      def show
        @agent = @project.ai_agent_settings
      end

      def create
        @agent = @project.ai_agent_settings
        @question = params[:question].to_s.squish.first(1_000)
        @user_id = params[:user_id].to_s.strip.presence
        @roles = params[:roles].to_s.split(/[\s,]+/).compact_blank
        @result = Ai::Answer.call(agent: @agent, question: @question, user_id: @user_id, roles: @roles) if @question.present?
        render :show
      rescue Ai::Client::Error => e
        @error = e.message
        render :show
      end
    end
  end
end
