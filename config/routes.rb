Rails.application.routes.draw do
  devise_for :admin_users,
             path: "admin",
             skip: [ :registrations ],
             controllers: { sessions: "admin/sessions" }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "home#index"

  resource :onboarding, only: [], controller: "onboarding" do
    get :age
    post :confirm_age
    get :mood
    post :select_mood
    get :tags
    post :complete
  end

  get "privacy", to: "pages#privacy"
  get "terms", to: "pages#terms"
  get "community-guidelines", to: "pages#community_guidelines"
  get "about", to: "pages#about"

  get "health", to: "health#show"

  resource :matching, only: %i[show create], controller: "matching"
  resources :conversations, only: %i[show] do
    member do
      post :end
      post :report
      post :block
    end
  end

  namespace :admin do
    root to: "dashboard#show"
    resources :reports, only: %i[index show update]
    resources :users, only: %i[index show], param: :anon_id
    post "users/:anon_id/moderate", to: "moderations#create", as: :user_moderate
  end
end
