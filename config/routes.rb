Rails.application.routes.draw do
  resource :session, only: %i[new create destroy]
  resources :passwords, param: :token, only: %i[new create edit update]

  get "up" => "rails/health#show", as: :rails_health_check

  namespace :admin do
    root "projects#index"
    resources :users, except: :show
    resources :projects, param: :slug do
      scope module: :projects do
        resource :credentials, only: :update
        resource :report, only: :show
        resources :collections, except: :show, param: :slug
        resources :conversations, only: :show
        resources :articles, param: :slug do
          resource :publication, only: %i[create destroy], module: :articles
        end
      end
    end
  end

  # The embeddable messenger, loaded in an iframe by public/widget/v1/loader.js.
  scope "widget/:widget_key", module: :widget, as: :widget do
    root "homes#show", as: :home
    resource :conversation, only: :show do
      resources :messages, only: :create
      resource :resolution, only: :create
    end
    resources :articles, only: :show, param: :slug do
      resource :feedback, only: :create
    end
    resource :contact_request, only: %i[new create]
  end

  # A fake host page that embeds the widget, for trying it on the same port (never in production).
  get "demo", to: "demos#show", as: :demo if Rails.application.config.x.demo_tools

  # Public help centers live at /<project-slug>, so these routes come last.
  root "help_center/projects#index"
  scope ":project_slug", module: :help_center, as: :help_center, constraints: { project_slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ } do
    root "projects#show", as: :project
    get "search", to: "searches#show", as: :search
    resources :collections, only: :show, param: :slug
    resources :articles, only: :show, param: :slug do
      resource :feedback, only: :create
    end
  end
end
