module Projects
  # The installation guide: the widget snippet, identity verification and the REST API,
  # with code in several languages filled in with this project's keys (IntegrationGuide).
  class IntegrationsController < BaseController
    def show
      @guide = IntegrationGuide.new(project: @project, base_url: request.base_url)
    end
  end
end
