Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # The staff area: projects, their collections and articles, reports.
  root "projects#index"
  resources :projects, param: :slug, except: :destroy do
    scope module: :projects do
      resource :credentials, only: :update
      resource :copy, only: %i[new create]
      resource :enablement, only: %i[create destroy]
      resource :report, only: :show
      resources :collections, except: :show, param: :slug
      resources :roles, except: :show
      resources :popups do
        resource :activation, only: %i[create destroy], module: :popups
      end
      resources :conversations, only: :show
      resources :articles, param: :slug do
        resource :publication, only: %i[create destroy], module: :articles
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
    resources :articles, only: %i[index show], param: :slug do
      resource :feedback, only: :create
    end
    resource :contact_request, only: %i[new create]
    resource :popup, only: :show
  end
end
