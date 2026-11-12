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
      resources :conversations, only: :show
      resources :articles, param: :slug do
        resource :publication, only: %i[create destroy], module: :articles
      end
    end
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
      # Anything else under /api/v1 is a JSON 404, not Rails' HTML page.
      match "*path", to: "missing#show", via: :all
    end
  end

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
    resource :contact_request, only: %i[new create]
    resource :popup, only: :show
    resources :nps_surveys, only: [] do
      resource :response, only: %i[create update], controller: "nps_responses"
    end
  end
end
