Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # The staff area: projects, their collections and articles, reports.
  root "projects#index"
  resources :projects, param: :slug, except: :destroy do
    scope module: :projects do
      resources :credentials, only: :update
      resource :settings, only: %i[show update]
      resource :integration, only: :show
      resource :audit_log, only: :show
      resource :copy, only: %i[new create]
      resource :enablement, only: %i[create destroy]
      resource :report, only: :show
      resources :collections, except: :show, param: :slug
      resources :roles, except: :show
      resources :popups do
        resource :activation, only: %i[create destroy], module: :popups
      end
      resources :nps_surveys do
        resources :responses, only: :index, module: :nps_surveys
        resource :activation, only: %i[create destroy], module: :nps_surveys
      end
      # Emails: `delivery` sends one now, `schedule` sets or clears its send time.
      resource :email_preview, only: :create
      resources :email_campaigns, path: "emails" do
        scope module: :email_campaigns do
          resources :recipients, only: :index
          resource :delivery, only: :create
          resource :schedule, only: %i[create destroy]
          resource :test_email, only: :create
        end
      end
      resources :contacts, only: %i[index show destroy] do
        resource :subscription, only: %i[create destroy], module: :contacts
      end
      resources :conversations, only: :show
      # The AI agent (Ask AI): settings, knowledge (GitHub docs), data (the visitor's own, read only), a test playground and its answers.
      resource :ai_agent, only: %i[show update] do
        scope module: :ai_agents do
          resource :connection_test, only: :create
          resource :playground, only: %i[show create]
          resources :answers, only: :index
        end
      end
      resources :knowledge_sources, except: :show do
        resource :sync, only: :create, module: :knowledge_sources
      end
      resources :data_connectors, except: :show do
        scope module: :data_connectors do
          resource :connection_test, only: :create
          resources :queries, only: %i[new create edit update destroy]
        end
      end
      resources :articles, param: :slug do
        resource :publication, only: %i[create destroy], module: :articles
      end
    end
  end

  # The Inbox: the support team's live chats with widget visitors, across every project.
  namespace :inbox do
    root "chats#index"
    resources :chats, only: %i[index show] do
      scope module: :chats do
        resources :messages, only: :create
        resource :assignment, only: %i[create destroy]
        resource :closure, only: %i[create destroy]
        resource :priority, only: %i[create destroy]
        resources :tickets, only: %i[show new create]
      end
    end
    resources :saved_replies, except: :show
    resources :teammates, except: :show
    # "You are": which teammate is acting, until there's a login.
    resource :current_teammate, only: :update
    resource :availability, only: :update
    resource :heartbeat, only: :create
  end

  # The REST API, for the servers of sites that use a project: authenticated by the project's
  # API key as a Bearer token (Api::V1::BaseController).
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      resource :project, only: :show
      resources :collections, only: :index
      get "articles/search", to: "searches#show", as: :article_search
      resources :articles, only: %i[index show], param: :slug
      resources :contact_requests, only: :create
      resources :popups, except: %i[new edit]
      resources :nps_surveys, only: %i[index show] do
        resources :responses, only: :index, module: :nps_surveys
      end
      resources :contacts, except: %i[new edit]
      # Anything else under /api/v1 is a JSON 404, not Rails' HTML page.
      match "*path", to: "missing#show", via: :all
    end
  end

  # The links in campaign emails (EmailCampaignMailer), found by the delivery's secret `token`, which goes
  # in the query string so filter_parameters keeps it out of the logs (a path segment would be logged).
  scope "email", module: :email_deliveries, as: :email do
    resource :open, only: :show
    resource :click, only: :show
    resource :unsubscribe, only: %i[show create]
  end

  # The dev mailbox: every email the app sends in development, at /letter_opener.
  mount LetterOpenerWeb::Engine, at: "/letter_opener" if Rails.env.development?

  # The embeddable messenger, loaded in an iframe by public/widget/v1/loader.js.
  scope "widget/:widget_key", module: :widget, as: :widget do
    root "homes#show", as: :home
    resource :conversation, only: :show do
      resources :messages, only: :create
      resource :resolution, only: :create
    end
    resources :articles, only: %i[index show], param: :slug do
      resource :feedback, only: :create
    end
    # The Support tab: a live chat with the team (Chat). `ending` is the visitor ending it.
    resource :chat, only: %i[show create] do
      resources :messages, only: :create, controller: "chat_messages"
      resource :ending, only: :create, controller: "chat_endings"
      resource :rating, only: :create, controller: "chat_ratings"
    end
    resource :popup, only: :show
    resources :nps_surveys, only: [] do
      resource :response, only: %i[create update], controller: "nps_responses"
    end
  end
end
