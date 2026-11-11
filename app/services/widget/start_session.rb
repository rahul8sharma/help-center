module Widget
  # Builds the widget session from the parameters the loader script puts on
  # the iframe URL.
  class StartSession < ApplicationService
    def initialize(project:, params:, verifier: VerifyIdentity)
      @project = project
      @params = params
      @verifier = verifier
    end

    def call
      WidgetSession.new(
        project_id: @project.id,
        visitor_token: visitor_token,
        user_id: @params[:user_id].to_s.first(255),
        name: @params[:name].to_s.first(120),
        email: @params[:email].to_s.first(255),
        verified: @verifier.call(project: @project, user_id: @params[:user_id], user_hash: @params[:user_hash])
      )
    end

    private

    def visitor_token
      token = @params[:visitor].to_s
      token.match?(WidgetSession::VISITOR_FORMAT) ? token : SecureRandom.uuid
    end
  end
end
