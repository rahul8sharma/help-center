module Widget
  # The widget runs inside an iframe on other sites (e.g. the exhibitor portal),
  # where browsers may block our cookies. So it keeps no session or CSRF cookie:
  # who the visitor is travels in a signed `token` parameter instead (see
  # WidgetSession), and the iframe may only be embedded by the project's allowed origins.
  class BaseController < ApplicationController
    skip_forgery_protection
    layout "widget"

    # The controller behind each widget tab, for the tab bar's current item.
    TAB_CONTROLLERS = { "homes" => "home", "conversations" => "ask", "articles" => "articles", "chats" => "support",
                        "chat_messages" => "support", "chat_endings" => "support", "chat_ratings" => "support" }.freeze
    # Where each tab opens.
    TAB_ROUTES = { "home" => :widget_home_path, "ask" => :widget_conversation_path,
                   "articles" => :widget_articles_path, "support" => :widget_chat_path }.freeze

    # Declared before set_project so the policy is in place even when set_project
    # renders the disabled page and halts the chain.
    content_security_policy do |policy|
      policy.frame_ancestors(-> { frame_ancestor_sources })
    end

    before_action :set_project, :set_widget_session
    after_action :allow_framing
    helper_method :widget_tab_path, :current_widget_tab

    # A 404 for the actions of a tab the project has switched off (Project#widget_tabs).
    def self.requires_tab(tab, **options)
      before_action(**options) { raise ActiveRecord::RecordNotFound unless @project.widget_tab?(tab) }
    end

    private

    # A disabled project's widget still opens on its sites, but only to say help
    # isn't available. Rendering here halts the chain before after_action, so the
    # framing header is lifted by hand.
    def set_project
      @project = Project.find_by!(widget_key: params[:widget_key])
      return if @project.enabled?

      allow_framing
      render "widget/unavailable", status: :not_found
    end

    # A new session starts on each page of the host site (the loader opens the widget and the
    # popup frame without a token), which is when its signed-in user is recorded as a contact.
    def set_widget_session
      @widget_session = WidgetSession.from_token(params[:token], project: @project)
      return if @widget_session

      @widget_session = StartSession.call(project: @project, params: params)
      # Not for a disabled project: its widget says help isn't available (the popup frame still opens).
      Contacts::Track.call(project: @project, session: @widget_session) if @project.enabled?
    end

    # URLs are only built after set_widget_session has run.
    def default_url_options
      super.merge(widget_key: @project.widget_key, token: widget_token, path: page_path).compact
    end

    def widget_token = @widget_token ||= @widget_session.to_token

    def widget_tab_path(tab) = public_send(TAB_ROUTES.fetch(tab))

    def current_widget_tab = TAB_CONTROLLERS[controller_name]

    # The host page the visitor is on, recorded on conversations and chats.
    def page_path = params[:path].to_s.first(2_000).presence

    # The published articles this visitor may see (Article.visible_to their roles).
    def visible_articles = @project.articles.published.visible_to(@widget_session.roles)

    def current_conversation
      @project.conversations.find_by(viewer: @widget_session.viewer_key)
    end

    # The visitor's newest chat on the Support tab: open, or closed within Chat::RECENT_WINDOW.
    def current_chat
      chat = @project.chats.where(viewer: @widget_session.viewer_key).order(created_at: :desc).first
      chat if chat&.current?
    end

    # No session cookie means no CSRF token, so forms mustn't try to embed one.
    def protect_against_forgery? = false

    def frame_ancestor_sources = @project.allowed_origins.presence || [ :none ]

    def allow_framing
      response.headers.delete("X-Frame-Options")
    end
  end
end
