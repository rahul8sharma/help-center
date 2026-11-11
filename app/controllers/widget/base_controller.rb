module Widget
  # The widget runs inside an iframe on other sites (e.g. the exhibitor portal),
  # where browsers may block our cookies. So it keeps no session or CSRF cookie:
  # who the visitor is travels in a signed `token` parameter instead (see
  # WidgetSession), and the iframe may only be embedded by the project's allowed origins.
  class BaseController < ApplicationController
    allow_unauthenticated_access
    skip_forgery_protection
    layout "widget"

    before_action :set_project, :set_widget_session
    after_action :allow_framing

    content_security_policy do |policy|
      policy.frame_ancestors(-> { frame_ancestor_sources })
    end

    private

    def set_project
      @project = Project.published.find_by!(widget_key: params[:widget_key])
    end

    def set_widget_session
      @widget_session = WidgetSession.from_token(params[:token], project: @project) ||
        StartSession.call(project: @project, params: params)
    end

    # URLs are only built after set_widget_session has run.
    def default_url_options
      super.merge(widget_key: @project.widget_key, token: widget_token, path: page_path).compact
    end

    def widget_token = @widget_token ||= @widget_session.to_token

    # The host page the visitor is on, for "suggested for this page".
    def page_path = params[:path].to_s.first(2_000).presence

    def current_conversation
      @project.conversations.find_by(visitor_token: @widget_session.visitor_token)
    end

    # No session cookie means no CSRF token, so forms mustn't try to embed one.
    def protect_against_forgery? = false

    def frame_ancestor_sources = @project.allowed_origins.presence || [ :none ]

    def allow_framing
      response.headers.delete("X-Frame-Options")
    end
  end
end
