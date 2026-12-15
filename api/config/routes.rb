Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  mount ActionCable.server => "/cable"

  namespace :api do
    namespace :v1 do
      get "cities/:slug", to: "cities#show"

      namespace :admin do
        resource :session, only: %i[create show]
        get "meta", to: "meta#show"
        resources :questions, only: %i[index show update] do
          member { post :approve; post :reject; post :reset }
        end
        resources :batches, only: %i[index show create]
        get "metrics", to: "metrics#show"
      end
      scope "cities/:city_slug" do
        post "rooms", to: "rooms#create"
        get "rooms/:code", to: "rooms#show"
        post "rooms/:code/players", to: "rooms#join"
        get "rooms/:code/me", to: "rooms#me"
        post "rooms/:code/bots", to: "rooms#bots"
      end
    end
  end

  root "static#index"
  get "*path", to: "static#index", constraints: ->(req) { !req.path.include?(".") && !req.path.start_with?("/api", "/cable", "/up", "/rails") }
end
