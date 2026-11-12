module Widget
  # Builds the widget session from the parameters the loader script puts on
  # the iframe URL.
  class StartSession < ApplicationService
    # A longer user id is ignored rather than cut short, so the id kept is always the one the userHash signed.
    MAX_USER_ID = 255

    def initialize(project:, params:, verifier: VerifyIdentity)
      @project = project
      @params = params
      @verifier = verifier
    end

    def call
      verified = @verifier.call(project: @project, user_id:, user_hash: @params[:user_hash], roles: roles)
      # With Settings > "Require verified identity" on, an unverified visitor is anonymous: their claims are dropped.
      identity = verified || !@project.require_verified_identity? ? identity_params : {}
      WidgetSession.new(project_id: @project.id, visitor_token: visitor_token, verified: verified, roles: roles, **identity)
    end

    private

    def identity_params
      { user_id:, name: @params[:name].to_s.first(120), email: @params[:email].to_s.first(255) }
    end

    def user_id
      id = @params[:user_id].to_s
      id.presence if id.length <= MAX_USER_ID
    end

    # The "roles" param is a comma-separated list of role keys.
    def roles = VerifyIdentity.normalize_roles(@params[:roles].to_s.first(1_000).split(",")).first(20)

    def visitor_token
      token = @params[:visitor].to_s
      token.match?(WidgetSession::VISITOR_FORMAT) ? token : SecureRandom.uuid
    end
  end
end
